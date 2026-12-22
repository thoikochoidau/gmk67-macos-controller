import CoreGraphics

struct KeyDef {
    let name: String
    let label: String
    let x: Int
    let y: Int
    let w: Int
    let h: Int
    let idx: Int
}

// Auto-generated from the verified Zuoya GMK67 KeyboardLayout (bitten-security/zuoya-gmk67).
// idx = vendor light_index (also the remap table slot). Do not edit by hand.
let LAYOUT_W: CGFloat = 800
let LAYOUT_H: CGFloat = 300
let KEY_DEFS: [KeyDef] = [
    KeyDef(name: "esc", label: "esc", x: 29, y: 32, w: 38, h: 38, idx: 1),
    KeyDef(name: "1", label: "1", x: 77, y: 32, w: 38, h: 38, idx: 20),
    KeyDef(name: "2", label: "2", x: 122, y: 32, w: 38, h: 38, idx: 21),
    KeyDef(name: "3", label: "3", x: 171, y: 32, w: 38, h: 38, idx: 22),
    KeyDef(name: "4", label: "4", x: 218, y: 32, w: 38, h: 38, idx: 23),
    KeyDef(name: "5", label: "5", x: 264, y: 32, w: 38, h: 38, idx: 24),
    KeyDef(name: "6", label: "6", x: 310, y: 32, w: 38, h: 38, idx: 25),
    KeyDef(name: "7", label: "7", x: 356, y: 32, w: 38, h: 38, idx: 26),
    KeyDef(name: "8", label: "8", x: 403, y: 32, w: 38, h: 38, idx: 27),
    KeyDef(name: "9", label: "9", x: 450, y: 32, w: 38, h: 38, idx: 28),
    KeyDef(name: "0", label: "0", x: 497, y: 32, w: 38, h: 38, idx: 29),
    KeyDef(name: "-", label: "-", x: 544, y: 32, w: 38, h: 38, idx: 30),
    KeyDef(name: "=", label: "=", x: 590, y: 32, w: 38, h: 38, idx: 31),
    KeyDef(name: "backspace", label: "⌫", x: 635, y: 32, w: 85, h: 38, idx: 103),
    KeyDef(name: "tab", label: "tab", x: 29, y: 83, w: 60, h: 38, idx: 37),
    KeyDef(name: "Q", label: "Q", x: 100, y: 83, w: 38, h: 38, idx: 38),
    KeyDef(name: "W", label: "W", x: 147, y: 83, w: 38, h: 38, idx: 39),
    KeyDef(name: "E", label: "E", x: 194, y: 83, w: 38, h: 38, idx: 40),
    KeyDef(name: "R", label: "R", x: 241, y: 83, w: 38, h: 38, idx: 41),
    KeyDef(name: "T", label: "T", x: 288, y: 83, w: 38, h: 38, idx: 42),
    KeyDef(name: "Y", label: "Y", x: 335, y: 83, w: 38, h: 38, idx: 43),
    KeyDef(name: "U", label: "U", x: 380, y: 83, w: 38, h: 38, idx: 44),
    KeyDef(name: "I", label: "I", x: 427, y: 83, w: 38, h: 38, idx: 45),
    KeyDef(name: "O", label: "O", x: 472, y: 83, w: 38, h: 38, idx: 46),
    KeyDef(name: "P", label: "P", x: 518, y: 83, w: 38, h: 38, idx: 47),
    KeyDef(name: "[", label: "[", x: 566, y: 83, w: 38, h: 38, idx: 48),
    KeyDef(name: "]", label: "]", x: 613, y: 83, w: 38, h: 38, idx: 49),
    KeyDef(name: "\\|", label: "\\|", x: 658, y: 83, w: 65, h: 38, idx: 67),
    KeyDef(name: "del", label: "⌦", x: 728, y: 83, w: 38, h: 38, idx: 119),
    KeyDef(name: "Caps", label: "⇪", x: 29, y: 132, w: 70, h: 38, idx: 55),
    KeyDef(name: "A", label: "A", x: 112, y: 132, w: 38, h: 38, idx: 56),
    KeyDef(name: "S", label: "S", x: 158, y: 132, w: 38, h: 38, idx: 57),
    KeyDef(name: "D", label: "D", x: 204, y: 132, w: 38, h: 38, idx: 58),
    KeyDef(name: "F", label: "F", x: 250, y: 132, w: 38, h: 38, idx: 59),
    KeyDef(name: "G", label: "G", x: 296, y: 132, w: 38, h: 38, idx: 60),
    KeyDef(name: "H", label: "H", x: 342, y: 132, w: 38, h: 38, idx: 61),
    KeyDef(name: "J", label: "J", x: 389, y: 132, w: 38, h: 38, idx: 62),
    KeyDef(name: "K", label: "K", x: 436, y: 132, w: 38, h: 38, idx: 63),
    KeyDef(name: "L", label: "L", x: 483, y: 132, w: 38, h: 38, idx: 64),
    KeyDef(name: ";", label: ";", x: 530, y: 132, w: 38, h: 38, idx: 65),
    KeyDef(name: "'\"", label: "'\"", x: 577, y: 132, w: 38, h: 38, idx: 66),
    KeyDef(name: "enter", label: "return", x: 625, y: 132, w: 95, h: 38, idx: 85),
    KeyDef(name: "page up", label: "pgup", x: 728, y: 132, w: 38, h: 38, idx: 118),
    KeyDef(name: "shift", label: "⇧", x: 29, y: 179, w: 93, h: 38, idx: 73),
    KeyDef(name: "Z", label: "Z", x: 135, y: 179, w: 38, h: 38, idx: 74),
    KeyDef(name: "X", label: "X", x: 181, y: 179, w: 38, h: 38, idx: 75),
    KeyDef(name: "C", label: "C", x: 227, y: 179, w: 38, h: 38, idx: 76),
    KeyDef(name: "V", label: "V", x: 273, y: 179, w: 38, h: 38, idx: 77),
    KeyDef(name: "B", label: "B", x: 320, y: 179, w: 38, h: 38, idx: 78),
    KeyDef(name: "N", label: "N", x: 367, y: 179, w: 38, h: 38, idx: 79),
    KeyDef(name: "M", label: "M", x: 414, y: 179, w: 38, h: 38, idx: 80),
    KeyDef(name: "<", label: "<", x: 461, y: 179, w: 38, h: 38, idx: 81),
    KeyDef(name: ">", label: ">", x: 508, y: 179, w: 38, h: 38, idx: 82),
    KeyDef(name: "?", label: "?", x: 555, y: 179, w: 38, h: 38, idx: 83),
    KeyDef(name: "shift", label: "⇧", x: 602, y: 179, w: 70, h: 38, idx: 84),
    KeyDef(name: "↑", label: "↑", x: 682, y: 179, w: 38, h: 38, idx: 101),
    KeyDef(name: "page down", label: "pgdn", x: 728, y: 179, w: 38, h: 38, idx: 121),
    KeyDef(name: "control", label: "⌃", x: 29, y: 231, w: 46, h: 38, idx: 91),
    KeyDef(name: "win", label: "⌘", x: 90, y: 231, w: 46, h: 38, idx: 92),
    KeyDef(name: "alt", label: "⌥", x: 148, y: 231, w: 46, h: 38, idx: 93),
    KeyDef(name: "space", label: "space", x: 205, y: 231, w: 285, h: 38, idx: 94),
    KeyDef(name: "alt", label: "⌥", x: 497, y: 231, w: 46, h: 38, idx: 95),
    KeyDef(name: "fn", label: "fn", x: 555, y: 231, w: 46, h: 38, idx: 96),
    KeyDef(name: "←", label: "←", x: 636, y: 229, w: 38, h: 38, idx: 99),
    KeyDef(name: "↓", label: "↓", x: 682, y: 229, w: 38, h: 38, idx: 100),
    KeyDef(name: "→", label: "→", x: 728, y: 229, w: 38, h: 38, idx: 102),
]
