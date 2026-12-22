// Protocol tables for the Zuoya GMK67 (USB 05ac:024f, firmware family HFD801).
// Reverse-engineered & verified by bitten-security/zuoya-gmk67, yasasgit/gmk67-openrgb
// and dogethememe3/gmk67ctl. See docs in the project README.

import Foundation

enum GMK {
    static let vendorID = 0x05ac
    static let productID = 0x024f
    static let reportSize = 64          // RS: 64-byte HID feature report (report id 0)
    static let area = 576               // 9 pages of 64 bytes
    static let perKeySlots = 143        // slots 0..142; slot 143 region holds aa 55 trailer
    static let fnUsage = 0xaf            // vendor's HID code for the Fn / momentary-layer key
}

struct LightEffect: Identifiable, Hashable {
    let id: Int          // effect byte written to page[0]
    let name: String
    var animated = true  // the keyboard animates it (speed/direction apply)
    var multicolor = false // ignores the chosen color (runs its own rainbow)
}

// Effect ids 1..8 are captured from the vendor app; 9..19 follow the vendor list order.
// 0x80 (custom per-key) is handled separately. "off" = 0.
let EFFECTS: [LightEffect] = [
    .init(id: 1,  name: "Static",     animated: false),
    .init(id: 2,  name: "Single On",  animated: false),
    .init(id: 3,  name: "Single Off", animated: false),
    .init(id: 4,  name: "Glittering"),
    .init(id: 5,  name: "Falling"),
    .init(id: 6,  name: "Colorful",   multicolor: true),
    .init(id: 7,  name: "Breath"),
    .init(id: 8,  name: "Spectrum",   multicolor: true),
    .init(id: 9,  name: "Outward"),
    .init(id: 10, name: "Scrolling"),
    .init(id: 11, name: "Rolling"),
    .init(id: 12, name: "Rotating"),
    .init(id: 13, name: "Explode"),
    .init(id: 14, name: "Launch"),
    .init(id: 15, name: "Ripples"),
    .init(id: 16, name: "Flowing"),
    .init(id: 17, name: "Pulsating"),
    .init(id: 18, name: "Tilt"),
    .init(id: 19, name: "Shuttle"),
    .init(id: 0,  name: "Off",        animated: false),
]

struct KeyUsage: Identifiable, Hashable {
    var id: String { name }
    let name: String   // display name
    let usage: Int      // HID usage code
    let media: Bool     // consumer/media usage (16-bit)
}

// Remap targets. On stock HFD801 firmware only key->key (non-media) remaps take
// effect; media targets are written but ignored by the firmware (surfaced in UI).
let USAGES: [KeyUsage] = [
    // letters
    .init(name: "A", usage: 0x04, media: false), .init(name: "B", usage: 0x05, media: false),
    .init(name: "C", usage: 0x06, media: false), .init(name: "D", usage: 0x07, media: false),
    .init(name: "E", usage: 0x08, media: false), .init(name: "F", usage: 0x09, media: false),
    .init(name: "G", usage: 0x0a, media: false), .init(name: "H", usage: 0x0b, media: false),
    .init(name: "I", usage: 0x0c, media: false), .init(name: "J", usage: 0x0d, media: false),
    .init(name: "K", usage: 0x0e, media: false), .init(name: "L", usage: 0x0f, media: false),
    .init(name: "M", usage: 0x10, media: false), .init(name: "N", usage: 0x11, media: false),
    .init(name: "O", usage: 0x12, media: false), .init(name: "P", usage: 0x13, media: false),
    .init(name: "Q", usage: 0x14, media: false), .init(name: "R", usage: 0x15, media: false),
    .init(name: "S", usage: 0x16, media: false), .init(name: "T", usage: 0x17, media: false),
    .init(name: "U", usage: 0x18, media: false), .init(name: "V", usage: 0x19, media: false),
    .init(name: "W", usage: 0x1a, media: false), .init(name: "X", usage: 0x1b, media: false),
    .init(name: "Y", usage: 0x1c, media: false), .init(name: "Z", usage: 0x1d, media: false),
    // digits
    .init(name: "1", usage: 0x1e, media: false), .init(name: "2", usage: 0x1f, media: false),
    .init(name: "3", usage: 0x20, media: false), .init(name: "4", usage: 0x21, media: false),
    .init(name: "5", usage: 0x22, media: false), .init(name: "6", usage: 0x23, media: false),
    .init(name: "7", usage: 0x24, media: false), .init(name: "8", usage: 0x25, media: false),
    .init(name: "9", usage: 0x26, media: false), .init(name: "0", usage: 0x27, media: false),
    // symbols / punctuation
    .init(name: "` ~", usage: 0x35, media: false), .init(name: "- _", usage: 0x2d, media: false),
    .init(name: "= +", usage: 0x2e, media: false), .init(name: "[ {", usage: 0x2f, media: false),
    .init(name: "] }", usage: 0x30, media: false), .init(name: "\\ |", usage: 0x31, media: false),
    .init(name: "; :", usage: 0x33, media: false), .init(name: "' \"", usage: 0x34, media: false),
    .init(name: ", <", usage: 0x36, media: false), .init(name: ". >", usage: 0x37, media: false),
    .init(name: "/ ?", usage: 0x38, media: false),
    // control / nav
    .init(name: "Esc", usage: 0x29, media: false), .init(name: "Tab", usage: 0x2b, media: false),
    .init(name: "Return", usage: 0x28, media: false), .init(name: "Space", usage: 0x2c, media: false),
    .init(name: "Delete ⌫", usage: 0x2a, media: false), .init(name: "Forward Del ⌦", usage: 0x4c, media: false),
    .init(name: "Help/Ins", usage: 0x49, media: false), .init(name: "Home", usage: 0x4a, media: false),
    .init(name: "End", usage: 0x4d, media: false), .init(name: "PgUp", usage: 0x4b, media: false),
    .init(name: "PgDn", usage: 0x4e, media: false), .init(name: "PrintScreen", usage: 0x46, media: false),
    .init(name: "ScrollLock", usage: 0x47, media: false), .init(name: "Pause", usage: 0x48, media: false),
    .init(name: "CapsLock", usage: 0x39, media: false), .init(name: "Menu", usage: 0x65, media: false),
    .init(name: "Up", usage: 0x52, media: false), .init(name: "Down", usage: 0x51, media: false),
    .init(name: "Left", usage: 0x50, media: false), .init(name: "Right", usage: 0x4f, media: false),
    // modifiers (macOS names)
    .init(name: "⌃ Control", usage: 0xe0, media: false), .init(name: "⇧ Shift", usage: 0xe1, media: false),
    .init(name: "⌥ Option", usage: 0xe2, media: false), .init(name: "⌘ Command", usage: 0xe3, media: false),
    .init(name: "⌃ Control (R)", usage: 0xe4, media: false), .init(name: "⇧ Shift (R)", usage: 0xe5, media: false),
    .init(name: "⌥ Option (R)", usage: 0xe6, media: false), .init(name: "⌘ Command (R)", usage: 0xe7, media: false),
    // Fn / layer key. 0xaf is the vendor's own code for the Fn key (see KeyboardLayout.xml);
    // assigning it to a key makes that key the momentary Fn-layer trigger.
    .init(name: "Fn (layer key)", usage: 0xaf, media: false),
    // function row
    .init(name: "F1", usage: 0x3a, media: false), .init(name: "F2", usage: 0x3b, media: false),
    .init(name: "F3", usage: 0x3c, media: false), .init(name: "F4", usage: 0x3d, media: false),
    .init(name: "F5", usage: 0x3e, media: false), .init(name: "F6", usage: 0x3f, media: false),
    .init(name: "F7", usage: 0x40, media: false), .init(name: "F8", usage: 0x41, media: false),
    .init(name: "F9", usage: 0x42, media: false), .init(name: "F10", usage: 0x43, media: false),
    .init(name: "F11", usage: 0x44, media: false), .init(name: "F12", usage: 0x45, media: false),
    // media (may be ignored by stock firmware)
    .init(name: "Vol Up", usage: 0xe9, media: true), .init(name: "Vol Down", usage: 0xea, media: true),
    .init(name: "Mute", usage: 0xe2, media: true), .init(name: "Play/Pause", usage: 0xcd, media: true),
    .init(name: "Stop", usage: 0xb7, media: true), .init(name: "Prev Track", usage: 0xb6, media: true),
    .init(name: "Next Track", usage: 0xb5, media: true), .init(name: "Calculator", usage: 0x192, media: true),
]
