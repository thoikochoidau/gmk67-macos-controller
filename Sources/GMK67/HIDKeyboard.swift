// Low-level HID access to the GMK67 over IOKit.
//
// Transport (verified on the Zuoya GMK67 / HFD801): 64-byte HID feature reports
// (report id 0) on the wired keyboard interface. Every command is SET then GET;
// the reply echoes the command's first two bytes. The 2.4G dongle rejects these,
// so we skip it and probe for the interface that actually answers.
//
// macOS requires Input Monitoring permission to open the keyboard HID interface,
// otherwise IOHIDDeviceOpen returns kIOReturnNotPermitted.

import Foundation
import IOKit
import IOKit.hid

enum WireMode {
    case feature   // SET_REPORT(Feature,0) / GET_REPORT(Feature,0)  -- verified Zuoya path
    case output    // SET_REPORT(Output,0)  / GET_REPORT(Input,0)    -- variant fallback
}

enum HIDError: Error, CustomStringConvertible {
    case notPermitted
    case noDevice
    case ioError(String)

    var description: String {
        switch self {
        case .notPermitted: return "Input Monitoring permission is required."
        case .noDevice: return "No GMK67 found on a wired USB connection."
        case .ioError(let s): return s
        }
    }
}

final class HIDKeyboard {
    private var device: IOHIDDevice?
    private(set) var mode: WireMode = .feature
    private(set) var productName: String = ""

    static func checkAccess() -> Bool {
        IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
    }

    @discardableResult
    static func requestAccess() -> Bool {
        IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
    }

    var isOpen: Bool { device != nil }

    struct Presence { var anyFound = false; var wiredFound = false; var dongleFound = false }

    /// Enumerate matching HID devices without opening them (no permission needed
    /// to list), so setup can report whether the board is present and on cable.
    static func scan() -> Presence {
        var p = Presence()
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let match: [String: Any] = [
            kIOHIDVendorIDKey as String: GMK.vendorID,
            kIOHIDProductIDKey as String: GMK.productID,
        ]
        IOHIDManagerSetDeviceMatching(manager, match as CFDictionary)
        guard let set = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> else { return p }
        for dev in set {
            p.anyFound = true
            let name = (IOHIDDeviceGetProperty(dev, kIOHIDProductKey as CFString) as? String) ?? ""
            if name.localizedCaseInsensitiveContains("dongle") { p.dongleFound = true }
            else { p.wiredFound = true }
        }
        return p
    }

    // MARK: - Discovery

    /// Enumerate matching HID devices, skip the dongle, and keep the first one
    /// that answers a begin/end transaction. Throws .notPermitted if TCC blocks us.
    func connect() throws {
        close()
        if !HIDKeyboard.checkAccess() { throw HIDError.notPermitted }

        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let match: [String: Any] = [
            kIOHIDVendorIDKey as String: GMK.vendorID,
            kIOHIDProductIDKey as String: GMK.productID,
        ]
        IOHIDManagerSetDeviceMatching(manager, match as CFDictionary)
        guard let set = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>, !set.isEmpty else {
            throw HIDError.noDevice
        }

        // Prefer wired "USB DEVICE" collections; try dongles last.
        let candidates = set.sorted { a, b in
            rank(a) < rank(b)
        }

        for dev in candidates {
            let name = (IOHIDDeviceGetProperty(dev, kIOHIDProductKey as CFString) as? String) ?? ""
            if name.localizedCaseInsensitiveContains("dongle") { continue }
            if IOHIDDeviceOpen(dev, IOOptionBits(kIOHIDOptionsTypeNone)) != kIOReturnSuccess { continue }
            for tryMode in [WireMode.feature, .output] {
                device = dev
                mode = tryMode
                if probe() {
                    productName = name.isEmpty ? "GMK67" : name
                    return
                }
            }
            IOHIDDeviceClose(dev, IOOptionBits(kIOHIDOptionsTypeNone))
            device = nil
        }
        throw HIDError.noDevice
    }

    private func rank(_ dev: IOHIDDevice) -> Int {
        let name = (IOHIDDeviceGetProperty(dev, kIOHIDProductKey as CFString) as? String) ?? ""
        if name.localizedCaseInsensitiveContains("dongle") { return 2 }
        if name.localizedCaseInsensitiveContains("usb device") { return 0 }
        return 1
    }

    func close() {
        if let dev = device {
            IOHIDDeviceClose(dev, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        device = nil
    }

    // MARK: - Raw reports

    private func setReport(_ bytes: [UInt8]) -> Bool {
        guard let dev = device else { return false }
        precondition(bytes.count == GMK.reportSize)
        let type: IOHIDReportType = (mode == .feature) ? kIOHIDReportTypeFeature : kIOHIDReportTypeOutput
        return bytes.withUnsafeBufferPointer { buf in
            IOHIDDeviceSetReport(dev, type, 0, buf.baseAddress!, buf.count) == kIOReturnSuccess
        }
    }

    private func getReport() -> [UInt8]? {
        guard let dev = device else { return nil }
        let type: IOHIDReportType = (mode == .feature) ? kIOHIDReportTypeFeature : kIOHIDReportTypeInput
        var buf = [UInt8](repeating: 0, count: GMK.reportSize)
        var len = buf.count
        let rc = buf.withUnsafeMutableBufferPointer { p in
            IOHIDDeviceGetReport(dev, type, 0, p.baseAddress!, &len)
        }
        return rc == kIOReturnSuccess ? buf : nil
    }

    /// SET then (after a short settle) GET; verify the reply echoes the command.
    @discardableResult
    func send(_ payload: [UInt8]) -> Bool {
        var frame = [UInt8](repeating: 0, count: GMK.reportSize)
        for i in 0..<min(payload.count, GMK.reportSize) { frame[i] = payload[i] }
        guard setReport(frame) else { return false }
        usleep(30_000)
        guard let resp = getReport() else { return false }
        return resp.count >= 2 && resp[0] == frame[0] && resp[1] == frame[1]
    }

    /// Write-only report (no echo check) — used for consuming read pages.
    @discardableResult
    func writeRaw(_ payload: [UInt8]) -> Bool {
        var frame = [UInt8](repeating: 0, count: GMK.reportSize)
        for i in 0..<min(payload.count, GMK.reportSize) { frame[i] = payload[i] }
        return setReport(frame)
    }

    func readRaw() -> [UInt8]? { getReport() }

    private func probe() -> Bool {
        // begin + end transaction: harmless, and only the config interface echoes.
        let ok = send([0x04, 0x18])
        _ = send([0x04, 0xf0])
        return ok
    }
}
