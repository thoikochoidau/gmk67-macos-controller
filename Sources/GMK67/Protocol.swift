// High-level GMK67 commands, built on HIDKeyboard.
// Ported from dogethememe3/gmk67ctl (area.c / light.c / perkey.c / remap.c),
// verified on the Zuoya GMK67 (HFD801).

import Foundation

struct RGB: Equatable, Codable {
    var r: Int, g: Int, b: Int
    static let white = RGB(r: 255, g: 255, b: 255)
    static let black = RGB(r: 0, g: 0, b: 0)
}

enum RemapTarget: Equatable, Codable {
    case none                 // default function
    case key(Int)             // HID usage (key -> key)
    case media(Int)           // consumer usage (may be ignored by stock firmware)
    case macro(Int)           // macro slot (may be ignored by stock firmware)
}

struct LightState: Codable, Equatable {
    var effect: Int = 1       // 1 = static
    var rgb: RGB = .white
    var random: Bool = false  // rainbow / random color
    var brightness: Int = 16  // 0..16
    var speed: Int = 11       // 0..16
    var direction: Int = 0    // 0..3
}

struct GMK67Protocol {
    let kb: HIDKeyboard

    // MARK: transaction
    @discardableResult func begin() -> Bool { kb.send([0x04, 0x18]) }
    @discardableResult func end() -> Bool { kb.send([0x04, 0xf0]) }

    // MARK: lighting effect (04 13 + one page)
    @discardableResult
    func applyLight(_ s: LightState) -> Bool {
        var page = [UInt8](repeating: 0, count: GMK.reportSize)
        page[0] = UInt8(clamping: s.effect)
        page[1] = UInt8(clamping: s.rgb.r)
        page[2] = UInt8(clamping: s.rgb.g)
        page[3] = UInt8(clamping: s.rgb.b)
        page[8] = s.random ? 1 : 0
        page[9] = UInt8(clamping: clampInt(s.brightness, 0, 16))
        page[10] = UInt8(clamping: clampInt(s.speed, 0, 16))
        page[11] = UInt8(clamping: clampInt(s.direction, 0, 3))
        page[14] = 0xaa
        page[15] = 0x55
        return sendLightPage(page)
    }

    private func sendLightPage(_ page: [UInt8]) -> Bool {
        guard begin() else { return false }
        var ok = kb.send([0x04, 0x13, 0, 0, 0, 0, 0, 0, 1])
        ok = kb.send(page) && ok
        let e = end()
        return ok && e
    }

    // MARK: per-key custom RGB (04 23 area + switch to mode 0x80)
    @discardableResult
    func applyPerKey(colors: [Int: RGB], base: RGB, brightness: Int) -> Bool {
        var area = [UInt8](repeating: 0, count: GMK.area)
        for i in 0..<GMK.perKeySlots {
            let c = colors[i] ?? base
            area[i * 4] = UInt8(clamping: i)
            area[i * 4 + 1] = UInt8(clamping: c.r)
            area[i * 4 + 2] = UInt8(clamping: c.g)
            area[i * 4 + 3] = UInt8(clamping: c.b)
        }
        guard writeArea(cmd: 0x23, area: &area) else { return false }

        var page = [UInt8](repeating: 0, count: GMK.reportSize)
        page[0] = 0x80            // custom per-key mode
        page[8] = 1
        page[9] = UInt8(clamping: clampInt(brightness, 0, 16))
        page[10] = 0x0f
        page[14] = 0xaa
        page[15] = 0x55
        return sendLightPage(page)
    }

    // MARK: key remap (04 11 top layer, 04 27 Fn layer)
    @discardableResult
    /// Write both keymap layers the way the vendor app does (verified against
    /// DeviceDriver.exe): TOP layer = 0x11, Fn layer = 0x27. BOTH are rewritten
    /// from the current state every time, so there is never stale data, and each
    /// table is committed with an `04 02` before `04 f0` — that commit is what
    /// makes the remap actually persist on the board. `map` keys are light indices.
    func applyKeymap(top: [Int: RemapTarget], fn: [Int: RemapTarget]) -> Bool {
        // Momentary-layer fix: a key assigned Fn (0xAF) must be a layer key on
        // BOTH layers at the same index. The firmware turns the Fn layer on from
        // the normal-layer table, but reads the RELEASE from whatever layer is
        // active — so if the layer key isn't also in the Fn table, the release is
        // never counted and the layer sticks on until another layer key is hit.
        var fnMerged = fn
        for (idx, t) in top {
            if case .key(let u) = t, u == GMK.fnUsage { fnMerged[idx] = .key(GMK.fnUsage) }
        }
        var topT = keymapTable(top)
        var fnT = keymapTable(fnMerged)
        let a = writeArea(cmd: 0x11, area: &topT, commit: true)
        let b = writeArea(cmd: 0x27, area: &fnT, commit: true)
        return a && b
    }

    private func keymapTable(_ map: [Int: RemapTarget]) -> [UInt8] {
        var t = [UInt8](repeating: 0, count: GMK.area)
        for (idx, target) in map {
            guard idx >= 0, idx * 4 + 3 < GMK.area - 2 else { continue }
            switch target {
            case .none:
                break // zeroed = default
            case .key(let usage):
                t[idx * 4] = 0x02
                if usage >= 0xe0 && usage <= 0xe7 {
                    // Modifier keys (Ctrl/Shift/Alt/GUI) are written as a bitmask
                    // in byte 1, not as a usage — this is what the vendor app does.
                    t[idx * 4 + 1] = UInt8(1 << (usage - 0xe0))
                } else {
                    t[idx * 4 + 2] = UInt8(clamping: usage)
                }
            case .media(let usage):
                t[idx * 4] = 0x03
                t[idx * 4 + 1] = UInt8(clamping: usage & 0xff)
                t[idx * 4 + 2] = UInt8(clamping: usage >> 8)
            case .macro(let slot):
                t[idx * 4] = 0x06
                t[idx * 4 + 2] = UInt8(clamping: slot)
            }
        }
        return t
    }

    // MARK: shared 9-page area write
    // commit: send `04 02` before `04 f0`. Keymap tables need this to persist;
    // lighting/per-key tables do not use it.
    private func writeArea(cmd: UInt8, area: inout [UInt8], commit: Bool = false) -> Bool {
        area[GMK.area - 2] = 0xaa
        area[GMK.area - 1] = 0x55
        guard begin() else { return false }
        var ok = kb.send([0x04, cmd, 0, 0, 0, 0, 0, 0, 9])
        if ok {
            for i in 0..<9 {
                let page = Array(area[(i * GMK.reportSize)..<((i + 1) * GMK.reportSize)])
                if !kb.send(page) { ok = false; break }
            }
        }
        if ok && commit { ok = kb.send([0x04, 0x02]) }
        let e = end()
        return ok && e
    }
}

func clampInt(_ v: Int, _ lo: Int, _ hi: Int) -> Int { min(max(v, lo), hi) }
