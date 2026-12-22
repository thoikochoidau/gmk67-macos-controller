import Cocoa
import CoreGraphics
import ApplicationServices

/// macOS-side input engine. Two jobs:
///  1. Knob remap: the GMK67 knob is fixed in firmware to volume up/down/mute.
///     We intercept those system media-key events and run the configured action
///     instead. (This affects volume keys from *any* keyboard — documented.)
///  2. Macro typing: type a string of text via synthetic key events.
/// Both need Accessibility permission. Everything is opt-in; the tap only runs
/// while a knob remap that changes the default is enabled.
final class HostInput {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var config = KnobConfig()
    private let magic: Int64 = 0x474d4b3637 // marker on our own synthetic events

    // NX_KEYTYPE media key codes
    private enum MK {
        static let soundUp: Int32 = 0, soundDown: Int32 = 1, mute: Int32 = 7
        static let brightUp: Int32 = 2, brightDown: Int32 = 3
        static let play: Int32 = 16, next: Int32 = 17, prev: Int32 = 18
    }

    // MARK: permission

    static func hasAccessibility() -> Bool { AXIsProcessTrusted() }

    static func requestAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    // MARK: knob tap

    func updateKnob(_ c: KnobConfig) {
        config = c
        let needsTap = c.enabled && !(c.left == .volumeDown && c.right == .volumeUp && c.press == .mute)
        if c.enabled && Self.hasAccessibility() && needsTap { startTap() } else { stopTap() }
    }

    private func startTap() {
        guard tap == nil else { return }
        let mask = CGEventMask(1 << 14) // NSSystemDefined
        let cb: CGEventTapCallBack = { _, type, event, refcon in
            let me = Unmanaged<HostInput>.fromOpaque(refcon!).takeUnretainedValue()
            return me.handle(type, event)
        }
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                        options: .defaultTap, eventsOfInterest: mask, callback: cb,
                                        userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        tap = t
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, t, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
    }

    private func stopTap() {
        if let t = tap { CGEvent.tapEnable(tap: t, enable: false) }
        if let s = source { CFRunLoopRemoveSource(CFRunLoopGetMain(), s, .commonModes) }
        source = nil; tap = nil
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        // Let our own re-emitted events pass through untouched.
        if event.getIntegerValueField(.eventSourceUserData) == magic {
            return Unmanaged.passUnretained(event)
        }
        guard let ns = NSEvent(cgEvent: event), ns.subtype.rawValue == 8 else {
            return Unmanaged.passUnretained(event)
        }
        let data1 = ns.data1
        let keyCode = Int32((data1 & 0xFFFF0000) >> 16)
        let down = ((data1 & 0xFF00) >> 8) == 0x0A

        let action: HostAction
        switch keyCode {
        case MK.soundUp:   action = config.right   // knob clockwise
        case MK.soundDown: action = config.left    // knob counter-clockwise
        case MK.mute:      action = config.press   // knob press
        default: return Unmanaged.passUnretained(event)
        }
        if down { DispatchQueue.main.async { self.perform(action) } }
        return nil // swallow the original volume/mute event
    }

    // MARK: perform

    func perform(_ a: HostAction) {
        switch a {
        case .none: break
        case .volumeUp: postMedia(MK.soundUp)
        case .volumeDown: postMedia(MK.soundDown)
        case .mute: postMedia(MK.mute)
        case .playPause: postMedia(MK.play)
        case .nextTrack: postMedia(MK.next)
        case .prevTrack: postMedia(MK.prev)
        case .brightnessUp: postMedia(MK.brightUp)
        case .brightnessDown: postMedia(MK.brightDown)
        case .missionControl: postKey(126, flags: .maskControl) // Ctrl+Up
        case .spotlight: postKey(49, flags: .maskCommand)       // Cmd+Space
        case .launchpad: NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Launchpad.app"))
        }
    }

    private func postMedia(_ keyCode: Int32) {
        for down in [true, false] {
            let flags = down ? 0xA00 : 0xB00
            let data1 = (Int(keyCode) << 16) | flags
            guard let ev = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: [],
                                              timestamp: 0, windowNumber: 0, context: nil,
                                              subtype: 8, data1: data1, data2: -1),
                  let cg = ev.cgEvent else { continue }
            cg.setIntegerValueField(.eventSourceUserData, value: magic)
            cg.post(tap: .cgSessionEventTap)
        }
    }

    private func postKey(_ key: CGKeyCode, flags: CGEventFlags) {
        let src = CGEventSource(stateID: .combinedSessionState)
        if let d = CGEvent(keyboardEventSource: src, virtualKey: key, keyDown: true) {
            d.flags = flags; d.setIntegerValueField(.eventSourceUserData, value: magic)
            d.post(tap: .cgSessionEventTap)
        }
        if let u = CGEvent(keyboardEventSource: src, virtualKey: key, keyDown: false) {
            u.flags = flags; u.post(tap: .cgSessionEventTap)
        }
    }

    // MARK: macro typing

    /// Type a string wherever the cursor is, via synthetic Unicode key events.
    func typeText(_ s: String) {
        guard Self.hasAccessibility(), !s.isEmpty else { return }
        let src = CGEventSource(stateID: .combinedSessionState)
        for scalar in s.unicodeScalars {
            var ch = UniChar(scalar.value & 0xFFFF)
            if let d = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: true) {
                d.keyboardSetUnicodeString(stringLength: 1, unicodeString: &ch)
                d.post(tap: .cgSessionEventTap)
            }
            if let u = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: false) {
                u.keyboardSetUnicodeString(stringLength: 1, unicodeString: &ch)
                u.post(tap: .cgSessionEventTap)
            }
            usleep(1500)
        }
    }
}
