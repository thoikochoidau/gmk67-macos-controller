import Foundation
import SwiftUI
import ServiceManagement

enum ConnStatus: Equatable {
    case disconnected
    case needsPermission
    case connected(String)
    case failed(String)
}

struct PersistedState: Codable {
    var light = LightState()
    var perKeyColors: [Int: RGB] = [:]
    var perKeyBase: RGB = .black
    var perKeyBrightness: Int = 16
    var usePerKey: Bool = false
    var remapTop: [Int: RemapTarget] = [:]
    var remapFn: [Int: RemapTarget] = [:]
    var reapplyOnLaunch: Bool = true
    var profiles: [Profile] = []
    var activeProfileID: UUID? = nil
    var macros: [Macro] = []
    var knob = KnobConfig()
    var palettes: [Palette] = DEFAULT_PALETTES
    var capsIndicator: Bool = false
    var capsColor: RGB = RGB(r: 255, g: 40, b: 40)
}

@MainActor
final class AppState: ObservableObject {
    @Published var status: ConnStatus = .disconnected
    @Published var busy = false
    @Published var message = ""

    // editable UI state (mirrors PersistedState)
    @Published var light = LightState()
    @Published var perKeyColors: [Int: RGB] = [:]
    @Published var perKeyBase: RGB = .black
    @Published var perKeyBrightness = 16
    @Published var usePerKey = false
    @Published var remapTop: [Int: RemapTarget] = [:]
    @Published var remapFn: [Int: RemapTarget] = [:]
    @Published var reapplyOnLaunch = true
    @Published var launchAtLogin = false

    // Profiles / macros / knob / palettes
    @Published var profiles: [Profile] = []
    @Published var activeProfileID: UUID?
    @Published var macros: [Macro] = []
    @Published var knob = KnobConfig() { didSet { if knob != oldValue { onKnobChanged() } } }
    @Published var palettes: [Palette] = DEFAULT_PALETTES

    // Caps Lock indicator (macOS-watched; overlays the Caps key in per-key mode)
    @Published var capsIndicator = false { didSet { if capsIndicator != oldValue { onCapsToggleSetting() } } }
    @Published var capsColor = RGB(r: 255, g: 40, b: 40)
    @Published var capsActive = false
    static let capsKeyIndex = 55

    let hostInput = HostInput()
    private var lightDebounce: DispatchWorkItem?
    private var perKeyDebounce: DispatchWorkItem?
    private var capsTimer: Timer?

    // First-run setup checks
    struct Checks: Equatable {
        var permission = false
        var deviceDetected = false
        var wired = false
        var dongleOnly = false
        var connected = false
        var ran = false
    }
    @Published var checks = Checks()
    var isReady: Bool { if case .connected = status { return true } else { return false } }

    // Device objects live off the main actor: only ever touched on `io`.
    private nonisolated(unsafe) let kb = HIDKeyboard()
    private nonisolated(unsafe) let proto: GMK67Protocol
    private let io = DispatchQueue(label: "com.yungbae.gmk67.io")

    init() {
        proto = GMK67Protocol(kb: kb)
        load()
        launchAtLogin = (SMAppService.mainApp.status == .enabled)
        connect(initial: true)
    }

    // MARK: connection

    func connect(initial: Bool = false) {
        busy = true
        io.async { [weak self] in
            guard let self else { return }
            let outcome: Result<(String, Bool), Error>
            do {
                try self.kb.connect()
                outcome = .success((self.kb.productName, self.kb.mode == .feature))
            } catch {
                outcome = .failure(error)
            }
            Task { @MainActor in
                self.busy = false
                switch outcome {
                case .success(let (name, isFeature)):
                    self.status = .connected(name)
                    self.message = "Connected to \(name) (\(isFeature ? "feature" : "output") mode)."
                    if initial && self.reapplyOnLaunch { self.reapply() }
                case .failure(let error):
                    if case HIDError.notPermitted = error { self.status = .needsPermission }
                    else { self.status = initial ? .disconnected : .failed("\(error)") }
                    if !initial { self.message = "\(error)" }
                }
            }
        }
    }

    func requestPermission() {
        let granted = HIDKeyboard.requestAccess()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self else { return }
            self.runChecks()
            if !granted {
                self.message = "Enable “GMK67” under Input Monitoring, then click Quit & Reopen — macOS only applies it after a relaunch."
            }
        }
    }

    /// Relaunch the app so a just-granted TCC permission takes effect (a running
    /// process keeps its old permission state until it restarts).
    func relaunch() {
        NotificationCenter.default.post(name: .relaunchGMK67, object: nil)
    }

    /// Run the full first-run checklist: permission, device present, on cable, echo.
    func runChecks() {
        busy = true
        io.async { [weak self] in
            guard let self else { return }
            let perm = HIDKeyboard.checkAccess()
            let pres = HIDKeyboard.scan()
            var connected = false
            var name = ""
            var isFeature = true
            if perm {
                do { try self.kb.connect(); connected = self.kb.isOpen; name = self.kb.productName; isFeature = self.kb.mode == .feature }
                catch { connected = false }
            }
            Task { @MainActor in
                self.busy = false
                self.checks = Checks(permission: perm,
                                     deviceDetected: pres.anyFound,
                                     wired: pres.wiredFound,
                                     dongleOnly: pres.anyFound && !pres.wiredFound && pres.dongleFound,
                                     connected: connected,
                                     ran: true)
                if connected {
                    self.status = .connected(name)
                    self.message = "Connected to \(name) (\(isFeature ? "feature" : "output") mode)."
                } else if !perm {
                    self.status = .needsPermission
                } else if !pres.anyFound {
                    self.status = .disconnected
                    self.message = "No GMK67 detected. Connect it by USB cable."
                } else {
                    self.status = .failed("Detected but not responding — use a USB cable, not the dongle.")
                }
            }
        }
    }

    // MARK: apply operations

    /// Ensure connected, run `work` on the device, report the result on the main actor.
    private func run(_ label: String, _ work: @escaping (GMK67Protocol) -> Bool) {
        busy = true
        save()
        io.async { [weak self] in
            guard let self else { return }
            if !self.kb.isOpen {
                do { try self.kb.connect() }
                catch {
                    let notPermitted = (error as? HIDError).map { if case .notPermitted = $0 { return true } else { return false } } ?? false
                    Task { @MainActor in
                        self.busy = false
                        self.status = notPermitted ? .needsPermission : .failed("\(error)")
                        self.message = "\(error)"
                    }
                    return
                }
            }
            let ok = work(self.proto)
            let name = self.kb.productName
            if !ok { self.kb.close() }
            Task { @MainActor in
                self.busy = false
                self.message = ok ? "\(label): applied." : "\(label): failed (device did not accept it)."
                self.status = ok ? .connected(name) : .disconnected
            }
        }
    }

    func applyLighting() {
        usePerKey = false
        let s = light
        run("Lighting") { $0.applyLight(s) }
    }

    /// Per-key colors with the live Caps-Lock overlay applied when active.
    private func effectivePerKeyColors() -> [Int: RGB] {
        var colors = perKeyColors
        if capsIndicator && capsActive { colors[AppState.capsKeyIndex] = capsColor }
        return colors
    }

    func applyPerKey() {
        usePerKey = true
        let colors = effectivePerKeyColors(), base = perKeyBase, br = perKeyBrightness
        run("Per-key RGB") { $0.applyPerKey(colors: colors, base: base, brightness: br) }
    }

    /// Push the current keymap. Writes BOTH layers (top = remapTop, Fn = remapFn)
    /// from the current state, each committed so it persists on the board.
    func applyKeymap() {
        let top = remapTop, fn = remapFn
        run("Keymap") { $0.applyKeymap(top: top, fn: fn) }
    }

    /// Clear all remaps and write empty tables to BOTH layers. Returns every key —
    /// including Fn — to native firmware behavior and clears a stuck Fn layer.
    func resetLayout() {
        remapTop = [:]
        remapFn = [:]
        run("Reset keymap") { $0.applyKeymap(top: [:], fn: [:]) }
        save()
    }

    /// Swap the Fn and Caps Lock keys (what the Windows vendor app does):
    /// Caps becomes the momentary Fn-layer key (usage 0xAF, the vendor's own Fn
    /// code) and Fn becomes Caps Lock. Written to the top layer with the Fn
    /// layer kept at default.
    func swapFnCaps() {
        remapTop[Self.capsKeyIndex] = .key(0xAF) // Caps -> Fn (momentary layer)
        remapTop[96] = .key(0x39)                // Fn   -> Caps Lock
        applyKeymap()
        save()
    }

    /// Apply the vendor's Mac modifier layout to the bottom row (⌘/⌥ order).
    func applyMacModifiers() {
        remapTop[92] = .key(0xE2) // Win position -> Left Option
        remapTop[93] = .key(0xE3) // Alt position -> Left Command
        remapTop[95] = .key(0xE7) // Right Alt    -> Right Command
        applyKeymap()
        save()
    }

    func reapply() {
        if usePerKey {
            let colors = effectivePerKeyColors(), base = perKeyBase, br = perKeyBrightness
            run("Restore per-key") { $0.applyPerKey(colors: colors, base: base, brightness: br) }
        } else {
            let s = light
            run("Restore lighting") { $0.applyLight(s) }
        }
    }

    func resetToWhite() {
        light = LightState()
        usePerKey = false
        applyLighting()
    }

    /// Live apply while a slider / color is dragged, coalesced so we don't flood
    /// the device. The last change within the window is the one that lands.
    func applyLightingLive() {
        usePerKey = false
        lightDebounce?.cancel()
        let s = light
        let work = DispatchWorkItem { [weak self] in
            self?.run("Lighting") { $0.applyLight(s) }
        }
        lightDebounce = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    func applyPerKeyLive() {
        usePerKey = true
        perKeyDebounce?.cancel()
        let colors = effectivePerKeyColors(), base = perKeyBase, br = perKeyBrightness
        let work = DispatchWorkItem { [weak self] in
            self?.run("Per-key RGB") { $0.applyPerKey(colors: colors, base: base, brightness: br) }
        }
        perKeyDebounce = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
    }

    // MARK: profiles

    private func snapshot(_ name: String) -> Profile {
        Profile(name: name, light: light, usePerKey: usePerKey,
                perKeyColors: perKeyColors, perKeyBase: perKeyBase,
                perKeyBrightness: perKeyBrightness, remapTop: remapTop, remapFn: remapFn)
    }

    func saveCurrentAsProfile(name: String) {
        var p = snapshot(name.isEmpty ? "Profile \(profiles.count + 1)" : name)
        profiles.append(p)
        activeProfileID = p.id
        p = profiles[profiles.count - 1]
        save()
    }

    /// Overwrite the active profile with the current editor state.
    func updateActiveProfile() {
        guard let id = activeProfileID, let i = profiles.firstIndex(where: { $0.id == id }) else { return }
        let name = profiles[i].name
        profiles[i] = snapshot(name)
        profiles[i].id = id
        save()
    }

    func renameProfile(_ id: UUID, to name: String) {
        guard let i = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[i].name = name
        save()
    }

    func deleteProfile(_ id: UUID) {
        profiles.removeAll { $0.id == id }
        if activeProfileID == id { activeProfileID = nil }
        save()
    }

    /// Load a profile into the editor and push it to the keyboard.
    func applyProfile(_ id: UUID) {
        guard let p = profiles.first(where: { $0.id == id }) else { return }
        light = p.light
        usePerKey = p.usePerKey
        perKeyColors = p.perKeyColors
        perKeyBase = p.perKeyBase
        perKeyBrightness = p.perKeyBrightness
        remapTop = p.remapTop
        remapFn = p.remapFn
        activeProfileID = id
        // Push lighting (per-key or effect), then the keymap.
        if usePerKey { applyPerKey() } else { applyLighting() }
        applyKeymap()
        save()
    }

    var activeProfileName: String {
        guard let id = activeProfileID, let p = profiles.first(where: { $0.id == id }) else { return "Unsaved" }
        return p.name
    }

    // MARK: palettes

    /// Paint the whole keyboard from a palette using the chosen layout, switch
    /// to per-key mode, and preview on the board.
    func applyPalette(_ palette: Palette, layout: PaletteLayout) {
        guard !palette.colors.isEmpty else { return }
        let keys = KEY_DEFS
        var colors: [Int: RGB] = [:]
        switch layout {
        case .random:
            for k in keys { colors[k.idx] = palette.colors.randomElement()! }
        case .repeatSeq:
            for (i, k) in keys.enumerated() { colors[k.idx] = palette.colors[i % palette.colors.count] }
        case .rows:
            // group by y (row), one palette color per row
            let rows = Dictionary(grouping: keys, by: { $0.y }).keys.sorted()
            let rowIndex = Dictionary(uniqueKeysWithValues: rows.enumerated().map { ($1, $0) })
            for k in keys { colors[k.idx] = palette.colors[(rowIndex[k.y] ?? 0) % palette.colors.count] }
        case .gradient:
            let minX = keys.map { $0.x }.min() ?? 0
            let maxX = keys.map { $0.x }.max() ?? 1
            let span = max(1, maxX - minX)
            for k in keys {
                let t = Double(k.x - minX) / Double(span) * Double(palette.colors.count - 1)
                let i = Int(t.rounded())
                colors[k.idx] = palette.colors[min(max(i, 0), palette.colors.count - 1)]
            }
        }
        perKeyColors = colors
        usePerKey = true
        if isReady { applyPerKeyLive() }
        save()
    }

    func savePalette(_ p: Palette) {
        if let i = palettes.firstIndex(where: { $0.id == p.id }) { palettes[i] = p } else { palettes.append(p) }
        save()
    }
    func deletePalette(_ id: UUID) { palettes.removeAll { $0.id == id }; save() }

    // MARK: knob (macOS-side)

    private func onKnobChanged() {
        hostInput.updateKnob(knob)
        save()
    }

    func refreshHostInput() { hostInput.updateKnob(knob) }

    // MARK: caps lock indicator

    private func onCapsToggleSetting() {
        save()
        if capsIndicator { startCapsWatch() } else { stopCapsWatch(); reapplyCapsClear() }
    }

    private func startCapsWatch() {
        guard capsTimer == nil else { return }
        capsActive = CGEventSource.flagsState(.combinedSessionState).contains(.maskAlphaShift)
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.pollCaps() }
        }
        RunLoop.main.add(t, forMode: .common)
        capsTimer = t
        if usePerKey && isReady { applyPerKeyLive() }
    }

    private func stopCapsWatch() { capsTimer?.invalidate(); capsTimer = nil }

    private func pollCaps() {
        let on = CGEventSource.flagsState(.combinedSessionState).contains(.maskAlphaShift)
        if on != capsActive {
            capsActive = on
            if usePerKey && isReady { applyPerKeyLive() }
        }
    }

    /// When the feature is turned off, restore the Caps key to its painted color.
    private func reapplyCapsClear() {
        capsActive = false
        if usePerKey && isReady { applyPerKeyLive() }
    }

    // MARK: launch at login

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        } catch {
            message = "Launch at login: \(error.localizedDescription)"
        }
    }

    // MARK: persistence

    private var storeURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("GMK67", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("state.json")
    }

    func save() {
        let p = PersistedState(light: light, perKeyColors: perKeyColors, perKeyBase: perKeyBase,
                               perKeyBrightness: perKeyBrightness, usePerKey: usePerKey,
                               remapTop: remapTop, remapFn: remapFn, reapplyOnLaunch: reapplyOnLaunch,
                               profiles: profiles, activeProfileID: activeProfileID,
                               macros: macros, knob: knob, palettes: palettes,
                               capsIndicator: capsIndicator, capsColor: capsColor)
        if let data = try? JSONEncoder().encode(p) { try? data.write(to: storeURL) }
    }

    private func load() {
        guard let data = try? Data(contentsOf: storeURL),
              let p = try? JSONDecoder().decode(PersistedState.self, from: data) else { return }
        light = p.light; perKeyColors = p.perKeyColors; perKeyBase = p.perKeyBase
        perKeyBrightness = p.perKeyBrightness; usePerKey = p.usePerKey
        remapTop = p.remapTop; remapFn = p.remapFn; reapplyOnLaunch = p.reapplyOnLaunch
        profiles = p.profiles; activeProfileID = p.activeProfileID
        macros = p.macros; knob = p.knob
        palettes = p.palettes.isEmpty ? DEFAULT_PALETTES : p.palettes
        capsColor = p.capsColor; capsIndicator = p.capsIndicator
    }
}
