import Foundation

// MARK: - Color palettes

/// A named set of colors the user can apply across the keyboard (per-key),
/// or pick single colors from for effects.
struct Palette: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var colors: [RGB]
}

enum PaletteLayout: String, Codable, CaseIterable, Identifiable {
    case random, rows, gradient, repeatSeq
    var id: String { rawValue }
    var label: String {
        switch self {
        case .random: return "Random scatter"
        case .rows: return "By row"
        case .gradient: return "Gradient"
        case .repeatSeq: return "Repeat in order"
        }
    }
}

let DEFAULT_PALETTES: [Palette] = [
    Palette(name: "Rainbow 6", colors: [
        RGB(r: 255, g: 0, b: 0), RGB(r: 255, g: 128, b: 0), RGB(r: 255, g: 230, b: 0),
        RGB(r: 0, g: 200, b: 60), RGB(r: 0, g: 120, b: 255), RGB(r: 150, g: 0, b: 255)]),
    Palette(name: "Vaporwave", colors: [
        RGB(r: 255, g: 60, b: 160), RGB(r: 120, g: 80, b: 255), RGB(r: 0, g: 220, b: 255),
        RGB(r: 255, g: 240, b: 120)]),
    Palette(name: "Ice", colors: [
        RGB(r: 0, g: 180, b: 255), RGB(r: 120, g: 220, b: 255), RGB(r: 255, g: 255, b: 255),
        RGB(r: 60, g: 100, b: 255)]),
    Palette(name: "Fire", colors: [
        RGB(r: 255, g: 0, b: 0), RGB(r: 255, g: 90, b: 0), RGB(r: 255, g: 180, b: 0),
        RGB(r: 255, g: 40, b: 40)]),
]

// MARK: - Profiles (presets)

/// A full saved look + layout. Profiles are app-side presets the user can
/// switch between and apply to the keyboard in one action.
struct Profile: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var light = LightState()
    var usePerKey = false
    var perKeyColors: [Int: RGB] = [:]
    var perKeyBase: RGB = .black
    var perKeyBrightness = 16
    var remapTop: [Int: RemapTarget] = [:]
    var remapFn: [Int: RemapTarget] = [:]
}

// MARK: - Host-side actions (knob & macros, executed by macOS)

/// Actions this app can perform on macOS in response to an intercepted
/// knob turn/press or a macro trigger. These run only while the app is open
/// and require Accessibility permission.
enum HostAction: String, Codable, CaseIterable, Identifiable {
    case none, volumeUp, volumeDown, mute
    case playPause, nextTrack, prevTrack
    case brightnessUp, brightnessDown
    case missionControl, launchpad, spotlight

    var id: String { rawValue }
    var label: String {
        switch self {
        case .none: return "Do nothing"
        case .volumeUp: return "Volume up"
        case .volumeDown: return "Volume down"
        case .mute: return "Mute / unmute"
        case .playPause: return "Play / pause"
        case .nextTrack: return "Next track"
        case .prevTrack: return "Previous track"
        case .brightnessUp: return "Brightness up"
        case .brightnessDown: return "Brightness down"
        case .missionControl: return "Mission Control"
        case .launchpad: return "Launchpad"
        case .spotlight: return "Spotlight"
        }
    }
}

/// macOS-side knob remap. The GMK67 knob is fixed in firmware (volume/mute),
/// so this works by intercepting those events from this keyboard and running
/// the chosen action instead. Opt-in + experimental.
struct KnobConfig: Codable, Equatable {
    var enabled = false
    var left: HostAction = .volumeDown
    var right: HostAction = .volumeUp
    var press: HostAction = .mute
}

// MARK: - Macros

/// A macro types a string of text (and optionally a leading/trailing modifier
/// combo) when its trigger key is pressed. Playback is macOS-side (needs
/// Accessibility) because stock HFD801 firmware ignores on-device macro bindings.
struct Macro: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String = "New macro"
    var text: String = ""
    var triggerKeyName: String = ""   // KEY_DEFS name that fires it (optional)
}
