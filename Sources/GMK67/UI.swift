import SwiftUI
import AppKit

extension Notification.Name {
    static let openGMK67Settings = Notification.Name("openGMK67Settings")
    static let relaunchGMK67 = Notification.Name("relaunchGMK67")
}

// MARK: - Color helpers

extension Color {
    init(_ c: RGB) {
        self.init(.sRGB, red: Double(c.r) / 255, green: Double(c.g) / 255, blue: Double(c.b) / 255)
    }
    var isDark: Bool {
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? .black
        let lum = 0.299 * ns.redComponent + 0.587 * ns.greenComponent + 0.114 * ns.blueComponent
        return lum < 0.5
    }
}

func rgb(from color: Color) -> RGB {
    let ns = NSColor(color).usingColorSpace(.sRGB) ?? .white
    return RGB(r: Int((ns.redComponent * 255).rounded()),
              g: Int((ns.greenComponent * 255).rounded()),
              b: Int((ns.blueComponent * 255).rounded()))
}

// MARK: - Keyboard view

struct KeyboardView: View {
    let colorFor: (Int) -> Color
    let labelFor: (Int) -> String?
    let selected: Int?
    let onTap: (KeyDef) -> Void

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / LAYOUT_W
            ZStack(alignment: .topLeading) {
                ForEach(KEY_DEFS.indices, id: \.self) { i in
                    let k = KEY_DEFS[i]
                    let fill = colorFor(k.idx)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(fill)
                        .overlay(RoundedRectangle(cornerRadius: 4)
                            .stroke(selected == k.idx ? Color.accentColor : Color.black.opacity(0.35),
                                    lineWidth: selected == k.idx ? 2.5 : 1))
                        .overlay(Text(labelFor(k.idx) ?? k.label)
                            .font(.system(size: max(6, 9 * s * 1.6)))
                            .foregroundColor(fill.isDark ? .white : .black)
                            .lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 1))
                        .frame(width: CGFloat(k.w) * s - 2, height: CGFloat(k.h) * s - 2)
                        .offset(x: CGFloat(k.x) * s, y: CGFloat(k.y) * s)
                        .onTapGesture { onTap(k) }
                }
            }
        }
        .aspectRatio(LAYOUT_W / LAYOUT_H, contentMode: .fit)
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.85)))
    }
}

// MARK: - Shared bits

struct StatusDot: View {
    @EnvironmentObject var app: AppState
    var body: some View {
        Circle().fill(color).frame(width: 9, height: 9)
    }
    var color: Color {
        switch app.status {
        case .connected: return .green
        case .needsPermission: return .orange
        case .failed: return .red
        case .disconnected: return .gray
        }
    }
}

func statusText(_ s: ConnStatus) -> String {
    switch s {
    case .connected(let n): return n
    case .needsPermission: return "Input Monitoring needed"
    case .failed(let m): return m
    case .disconnected: return "Not connected"
    }
}

func sliderRow(_ label: String, value: Binding<Int>, range: ClosedRange<Int>,
               onEdit: (() -> Void)? = nil) -> some View {
    HStack {
        Text(label).frame(width: 90, alignment: .leading)
        Slider(value: Binding(get: { Double(value.wrappedValue) },
                              set: { value.wrappedValue = Int($0.rounded()); onEdit?() }),
               in: Double(range.lowerBound)...Double(range.upperBound), step: 1)
        Text("\(value.wrappedValue)").monospacedDigit().frame(width: 28, alignment: .trailing)
    }
}

// MARK: - Menu bar (compact)

struct MenuBarView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                StatusDot()
                Text(statusText(app.status)).font(.subheadline).fontWeight(.medium).lineLimit(1)
                Spacer()
                if app.busy { ProgressView().scaleEffect(0.5).frame(width: 14, height: 14) }
            }

            if app.isReady {
                HStack(spacing: 6) {
                    Image(systemName: "cable.connector").foregroundColor(.secondary).font(.caption)
                    Text("Wired · configurable").font(.caption).foregroundColor(.secondary)
                }

                // Profiles
                HStack(spacing: 6) {
                    Text("Profile").font(.caption).foregroundColor(.secondary).frame(width: 50, alignment: .leading)
                    Picker("", selection: Binding(
                        get: { app.activeProfileID ?? noProfile },
                        set: { if $0 != noProfile { app.applyProfile($0) } }
                    )) {
                        if app.activeProfileID == nil { Text("Unsaved").tag(noProfile) }
                        ForEach(app.profiles) { p in Text(p.name).tag(p.id) }
                    }.labelsHidden()
                }

                // Quick brightness (live)
                sliderRow("Brightness", value: $app.light.brightness, range: 0...16) {
                    if app.isReady { app.applyLightingLive() }
                }
                .font(.caption)

                HStack {
                    Button("All off") { app.light.effect = 0; app.applyLighting() }.controlSize(.small)
                    Button("White") { app.resetToWhite() }.controlSize(.small)
                }
            } else {
                Text("Open settings to finish setup.").font(.caption).foregroundColor(.secondary)
            }

            Divider()
            HStack {
                Button { NotificationCenter.default.post(name: .openGMK67Settings, object: nil) } label: {
                    Label("Open GMK67 Settings…", systemImage: "slider.horizontal.3")
                }
                Spacer()
            }
            HStack {
                Text(app.message).font(.caption2).foregroundColor(.secondary).lineLimit(1)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.controlSize(.small)
            }
        }
        .padding(12)
        .frame(width: 300)
        .onAppear { app.runChecks() }
    }

    private var noProfile: UUID { UUID(uuidString: "00000000-0000-0000-0000-000000000000")! }
}

// MARK: - Settings window

enum SettingsSection: String, CaseIterable, Identifiable {
    case lighting, perKey, palettes, remap, macros, knob, profiles, device, about
    var id: String { rawValue }
    var title: String {
        switch self {
        case .lighting: return "Lighting"
        case .perKey: return "Per-key RGB"
        case .palettes: return "Palettes"
        case .remap: return "Remap & Swap"
        case .macros: return "Macros"
        case .knob: return "Knob"
        case .profiles: return "Profiles"
        case .device: return "Device & Setup"
        case .about: return "About"
        }
    }
    var icon: String {
        switch self {
        case .lighting: return "lightbulb.fill"
        case .perKey: return "paintpalette.fill"
        case .palettes: return "swatchpalette.fill"
        case .remap: return "arrow.left.arrow.right"
        case .macros: return "text.cursor"
        case .knob: return "dial.min.fill"
        case .profiles: return "square.stack.3d.up.fill"
        case .device: return "gearshape.fill"
        case .about: return "info.circle.fill"
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @State private var section: SettingsSection = .lighting

    var body: some View {
        HStack(spacing: 0) {
            // Sidebar
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    StatusDot()
                    Text(statusText(app.status)).font(.caption).fontWeight(.medium).lineLimit(1)
                }.padding(.horizontal, 10).padding(.top, 10).padding(.bottom, 6)
                ForEach(SettingsSection.allCases) { s in
                    Button { section = s } label: {
                        HStack(spacing: 8) {
                            Image(systemName: s.icon).frame(width: 18)
                            Text(s.title)
                            Spacer()
                        }
                        .padding(.vertical, 6).padding(.horizontal, 10)
                        .background(RoundedRectangle(cornerRadius: 6)
                            .fill(section == s ? Color.accentColor.opacity(0.2) : Color.clear))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 6)
                }
                Spacer()
                Text(app.message).font(.caption2).foregroundColor(.secondary)
                    .lineLimit(3).padding(10)
            }
            .frame(width: 190)
            .background(Color.primary.opacity(0.04))

            Divider()

            // Detail
            ScrollView {
                Group {
                    switch section {
                    case .lighting: LightingSection()
                    case .perKey: PerKeySection()
                    case .palettes: PalettesSection()
                    case .remap: RemapSection()
                    case .macros: MacrosSection()
                    case .knob: KnobSection()
                    case .profiles: ProfilesSection()
                    case .device: DeviceSection()
                    case .about: AboutSection()
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: 740, height: 560)
        .onAppear { app.runChecks() }
    }
}

struct SectionTitle: View {
    let title: String, subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.title2).fontWeight(.semibold)
            Text(subtitle).font(.callout).foregroundColor(.secondary)
        }.padding(.bottom, 6)
    }
}

// MARK: - Lighting section

struct LightingSection: View {
    @EnvironmentObject var app: AppState
    private var effect: LightEffect { EFFECTS.first { $0.id == app.light.effect } ?? EFFECTS[0] }
    private func live() { if app.isReady { app.applyLightingLive() } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "Lighting", subtitle: "Whole-keyboard effects. Animated modes run on the keyboard itself.")

            // Effect grid
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(EFFECTS) { e in
                    Button { app.light.effect = e.id; live() } label: {
                        HStack(spacing: 6) {
                            Image(systemName: e.id == 0 ? "power" : (e.animated ? "waveform" : "circle.fill"))
                                .font(.caption2)
                            Text(e.name).lineLimit(1)
                            Spacer()
                        }
                        .padding(.vertical, 6).padding(.horizontal, 8)
                        .background(RoundedRectangle(cornerRadius: 6)
                            .fill(app.light.effect == e.id ? Color.accentColor.opacity(0.25) : Color.primary.opacity(0.06)))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }

            if effect.id != 0 {
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Color").fontWeight(.medium)
                        AdobeColorPicker(rgb: $app.light.rgb) { _ in live() }
                            .disabled(app.light.random || effect.multicolor)
                            .opacity(app.light.random || effect.multicolor ? 0.4 : 1)
                        // Quick palette colors
                        let quick = app.palettes.flatMap { $0.colors }.prefix(12)
                        if !quick.isEmpty {
                            HStack(spacing: 5) {
                                ForEach(Array(quick.enumerated()), id: \.offset) { _, c in
                                    RoundedRectangle(cornerRadius: 4).fill(Color(c))
                                        .frame(width: 18, height: 18)
                                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.primary.opacity(0.15)))
                                        .onTapGesture { app.light.random = false; app.light.rgb = c; live() }
                                }
                            }
                        }
                        Toggle("Rainbow / random colors", isOn: $app.light.random)
                            .onChange(of: app.light.random) { _ in live() }
                        if app.light.random && effect.animated {
                            Text("\(effect.name) will cycle through rainbow colors (firmware-driven).")
                                .font(.caption2).foregroundColor(.secondary)
                        }
                        if effect.multicolor {
                            Text("This effect runs its own multi-color animation; the color picker is ignored.")
                                .font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Settings").fontWeight(.medium)
                        sliderRow("Brightness", value: $app.light.brightness, range: 0...16) { live() }
                        sliderRow("Speed", value: $app.light.speed, range: 0...16) { live() }
                            .disabled(!effect.animated).opacity(effect.animated ? 1 : 0.4)
                        sliderRow("Direction", value: $app.light.direction, range: 0...3) { live() }
                            .disabled(!effect.animated).opacity(effect.animated ? 1 : 0.4)
                        if !effect.animated {
                            Text("Static effect — speed and direction don't apply.")
                                .font(.caption2).foregroundColor(.secondary)
                        }
                    }
                }
            }

            HStack {
                Button("Apply") { app.applyLighting() }.keyboardShortcut(.defaultAction)
                Button("Reset to white") { app.resetToWhite() }
                Spacer()
                Text(app.isReady ? "Live — changes apply as you edit" : "Connect to apply")
                    .font(.caption2).foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Per-key section

struct PerKeySection: View {
    @EnvironmentObject var app: AppState
    @State private var paint = RGB(r: 255, g: 0, b: 0)
    @State private var erase = false
    @State private var palSel: UUID?
    @State private var layout: PaletteLayout = .random
    private func live() { if app.isReady { app.applyPerKeyLive() } }
    private var chosenPalette: Palette? {
        app.palettes.first { $0.id == palSel } ?? app.palettes.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "Per-key RGB", subtitle: "Click keys to paint them individually. Switches the board to custom lighting.")

            KeyboardView(
                colorFor: { Color(app.perKeyColors[$0] ?? app.perKeyBase) },
                labelFor: { _ in nil }, selected: nil,
                onTap: { key in
                    if erase { app.perKeyColors[key.idx] = nil } else { app.perKeyColors[key.idx] = paint }
                    live()
                })

            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Paint color").fontWeight(.medium)
                    AdobeColorPicker(rgb: $paint)
                }
                VStack(alignment: .leading, spacing: 10) {
                    Toggle("Erase (clear key to base)", isOn: $erase)
                    HStack {
                        Button("Fill all") { for k in KEY_DEFS { app.perKeyColors[k.idx] = paint }; live() }
                        Button("Clear all") { app.perKeyColors.removeAll(); live() }
                    }
                    HStack(spacing: 8) {
                        Text("Base").frame(width: 40, alignment: .leading)
                        RoundedRectangle(cornerRadius: 4).fill(Color(app.perKeyBase))
                            .frame(width: 26, height: 20)
                            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.primary.opacity(0.2)))
                        Button("Set base to paint") { app.perKeyBase = paint; live() }.controlSize(.small)
                    }
                    sliderRow("Brightness", value: $app.perKeyBrightness, range: 0...16) { live() }
                }
            }

            Divider()

            // Palette fill
            VStack(alignment: .leading, spacing: 6) {
                Text("Fill from a palette").fontWeight(.medium)
                HStack {
                    Picker("", selection: Binding(
                        get: { chosenPalette?.id ?? palSel },
                        set: { palSel = $0 })) {
                        ForEach(app.palettes) { p in Text(p.name).tag(Optional(p.id)) }
                    }.labelsHidden().frame(width: 150)
                    Picker("", selection: $layout) {
                        ForEach(PaletteLayout.allCases) { l in Text(l.label).tag(l) }
                    }.labelsHidden().frame(width: 150)
                    Button("Apply palette") {
                        if let p = chosenPalette { app.applyPalette(p, layout: layout) }
                    }
                    if let p = chosenPalette {
                        HStack(spacing: 3) {
                            ForEach(Array(p.colors.enumerated()), id: \.offset) { _, c in
                                RoundedRectangle(cornerRadius: 3).fill(Color(c)).frame(width: 14, height: 14)
                            }
                        }
                    }
                    Spacer()
                }
                Text("Random/rows/gradient spread your palette across the keys (static). Firmware animated effects can't use a custom palette — they're single-color or built-in rainbow.")
                    .font(.caption2).foregroundColor(.secondary)
            }

            Divider()

            // Caps Lock indicator
            VStack(alignment: .leading, spacing: 6) {
                Toggle("Highlight Caps Lock key when active", isOn: $app.capsIndicator)
                HStack(spacing: 8) {
                    Text("Caps color").frame(width: 80, alignment: .leading)
                    RoundedRectangle(cornerRadius: 4).fill(Color(app.capsColor))
                        .frame(width: 26, height: 20)
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.primary.opacity(0.2)))
                    Button("Set to paint") { app.capsColor = paint; if app.capsActive { live() } }.controlSize(.small)
                    if app.capsActive { Label("Caps is ON", systemImage: "capslock.fill").font(.caption).foregroundColor(.orange) }
                }
                .disabled(!app.capsIndicator).opacity(app.capsIndicator ? 1 : 0.4)
                Text("Lights the Caps key while Caps Lock is on. Works in per-key mode and only while the app is running.")
                    .font(.caption2).foregroundColor(.secondary)
            }

            HStack {
                Button("Apply per-key RGB") { app.applyPerKey() }.keyboardShortcut(.defaultAction)
                Spacer()
                Text(app.isReady ? "Live — paints apply as you click" : "Connect to apply")
                    .font(.caption2).foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Remap & swap section

struct RemapSection: View {
    @EnvironmentObject var app: AppState
    @State private var fnLayer = false
    @State private var selected: Int?
    @State private var swapMode = false
    @State private var swapFirst: Int?
    private let fnIndex = 96
    private let capsIndex = 55

    private var map: [Int: RemapTarget] { fnLayer ? app.remapFn : app.remapTop }
    private func set(_ idx: Int, _ t: RemapTarget) {
        if fnLayer { app.remapFn[idx] = t } else { app.remapTop[idx] = t }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Remap & Swap",
                         subtitle: "Reassign any key, then click Apply. Remaps are saved in the keyboard itself (key→key works on stock firmware).")

            Picker("", selection: $fnLayer) {
                Text("Normal layer").tag(false)
                Text("Fn layer (held)").tag(true)
            }.pickerStyle(.segmented).labelsHidden().frame(width: 300)
            Text(fnLayer
                 ? "What each key sends WHILE Fn is held. Leave a key at Default to keep its built-in Fn function."
                 : "What each key sends normally.")
                .font(.caption).foregroundColor(.secondary)

            // One-click presets (always act on the normal layer)
            HStack(spacing: 8) {
                Button { app.swapFnCaps() } label: {
                    Label("Swap Fn ↔ Caps", systemImage: "arrow.left.arrow.right")
                }
                Button { app.applyMacModifiers() } label: {
                    Label("Mac modifiers (⌘/⌥)", systemImage: "command")
                }
                Button("Caps → Esc") { app.remapTop[capsIndex] = .key(0x29); app.applyKeymap() }
                Button("Caps → Control") { app.remapTop[capsIndex] = .key(0xe0); app.applyKeymap() }
            }.controlSize(.small)

            Toggle("Swap mode — click two keys to swap them", isOn: $swapMode)
                .onChange(of: swapMode) { _ in swapFirst = nil; selected = nil }

            KeyboardView(
                colorFor: { idx in
                    if swapMode && swapFirst == idx { return .orange.opacity(0.7) }
                    if selected == idx { return Color.accentColor.opacity(0.6) }
                    return isRemapped(idx) ? Color.blue.opacity(0.55) : Color(white: 0.25)
                },
                labelFor: { remapLabel($0) }, selected: selected,
                onTap: { key in handleTap(key.idx) })

            if swapMode {
                Text(swapFirst == nil ? "Click the first key to swap." : "Now click the second key.")
                    .font(.callout).foregroundColor(.secondary)
            } else if let idx = selected, let key = KEY_DEFS.first(where: { $0.idx == idx }) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("“\(key.label)” →").frame(width: 100, alignment: .leading)
                        Picker("", selection: Binding(
                            get: { targetName(map[idx] ?? .none) }, set: { applyNamed(idx, $0) }
                        )) {
                            Text("Default").tag("Default")
                            Divider()
                            ForEach(USAGES) { u in Text(u.media ? "\(u.name) (media)" : u.name).tag(u.name) }
                        }.labelsHidden().frame(width: 200)
                        Button("Reset key") { set(idx, .none) }.controlSize(.small)
                    }
                    if idx == fnIndex {
                        Text("Leave Fn at Default for native behavior (hold = Fn layer, tap = nothing). To swap it with Caps, use the Swap Fn ↔ Caps button, or set this to “Caps Lock” and set Caps to “Fn (layer key)”.")
                            .font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                Text("Select a key, then choose what it sends. Pick “Fn (layer key)” to make any key a momentary Fn.")
                    .font(.callout).foregroundColor(.secondary)
            }

            HStack {
                Button("Apply keymap") { app.applyKeymap() }
                    .keyboardShortcut(.defaultAction)
                Button(fnLayer ? "Clear Fn layer" : "Clear normal layer") {
                    if fnLayer { app.remapFn.removeAll() } else { app.remapTop.removeAll() }
                }
                Spacer()
                Button(role: .destructive) { app.resetLayout() } label: {
                    Label("Reset layout (fix stuck Fn)", systemImage: "arrow.counterclockwise")
                }
            }
            Text("Every Apply rewrites BOTH layers from the current state and commits them (04 02) so they persist — this is what the Windows vendor app does, and what fixes remaps that \"wouldn't stick\". Fn ↔ Caps makes Caps a momentary Fn and Fn a Caps Lock, using the vendor's own Fn code (0xAF). If the board is still stuck, click Reset layout, then unplug/replug the cable once. On stock firmware only key→key remaps take effect; media targets are usually ignored — use the Knob & Macros tabs for volume/media and text.")
                .font(.caption2).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func handleTap(_ idx: Int) {
        if swapMode {
            if let a = swapFirst { swap(a, idx); swapFirst = nil }
            else { swapFirst = idx }
        } else { selected = idx }
    }

    private func swap(_ a: Int, _ b: Int) {
        guard a != b, DEFAULT_USAGE[a] != nil, DEFAULT_USAGE[b] != nil else { return }
        let ea = effectiveUsage(a), eb = effectiveUsage(b)
        if let eb = eb { set(a, .key(eb)) }
        if let ea = ea { set(b, .key(ea)) }
        app.applyKeymap()
    }
    private func effectiveUsage(_ idx: Int) -> Int? {
        if case .key(let u) = map[idx] { return u }
        return DEFAULT_USAGE[idx]
    }
    private func isRemapped(_ idx: Int) -> Bool {
        if case .some(let t) = map[idx], t != .none { return true }; return false
    }
    private func remapLabel(_ idx: Int) -> String? {
        guard let t = map[idx], t != .none else { return nil }; return targetName(t)
    }
    private func targetName(_ t: RemapTarget) -> String {
        switch t {
        case .none: return "Default"
        case .key(let u), .media(let u): return USAGES.first { $0.usage == u }?.name ?? "key \(u)"
        case .macro(let s): return "macro:\(s)"
        }
    }
    private func applyNamed(_ idx: Int, _ name: String) {
        if name == "Default" { set(idx, .none) }
        else if let u = USAGES.first(where: { $0.name == name }) {
            set(idx, u.media ? .media(u.usage) : .key(u.usage))
        }
        app.applyKeymap()
    }
}

// MARK: - Macros section

struct MacrosSection: View {
    @EnvironmentObject var app: AppState
    @State private var acc = HostInput.hasAccessibility()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Macros", subtitle: "Type stored text on command. Runs on macOS (stock firmware ignores on-device macros).")

            if !acc {
                permissionBanner
            }

            ForEach($app.macros) { $m in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        TextField("Name", text: $m.name).textFieldStyle(.roundedBorder).frame(width: 160)
                        Spacer()
                        Button { app.hostInput.typeText(m.text) } label: { Label("Type now", systemImage: "cursorarrow.rays") }
                            .disabled(!acc || m.text.isEmpty)
                        Button(role: .destructive) { app.macros.removeAll { $0.id == m.id }; app.save() } label: {
                            Image(systemName: "trash")
                        }
                    }
                    TextField("Text to type…", text: $m.text, axis: .vertical)
                        .textFieldStyle(.roundedBorder).lineLimit(1...4)
                        .onChange(of: m.text) { _ in app.save() }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
            }

            Button { app.macros.append(Macro()); app.save() } label: { Label("Add macro", systemImage: "plus") }

            Text("“Type now” types the text wherever your cursor is. Auto-firing a macro from a physical key needs the experimental key interceptor (coming) — on stock firmware the keyboard itself can't store working macros.")
                .font(.caption2).foregroundColor(.secondary)
        }
        .onAppear { acc = HostInput.hasAccessibility() }
    }

    private var permissionBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Accessibility permission needed", systemImage: "lock.shield").fontWeight(.medium)
            Text("Typing text programmatically requires Accessibility access. Grant it, then reopen this window.")
                .font(.caption).foregroundColor(.secondary)
            HStack {
                Button("Grant Accessibility…") { HostInput.requestAccessibility() }
                Button("Open settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                }
                Button("Re-check") { acc = HostInput.hasAccessibility() }
            }
        }
        .padding(10).background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.14)))
    }
}

// MARK: - Knob section

struct KnobSection: View {
    @EnvironmentObject var app: AppState
    @State private var acc = HostInput.hasAccessibility()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Knob", subtitle: "The knob is fixed in firmware (volume/mute). Customize it on the macOS side instead.")

            VStack(alignment: .leading, spacing: 6) {
                Label("How this works", systemImage: "info.circle").fontWeight(.medium)
                Text("The GMK67 knob can't be remapped on the keyboard — it isn't in the firmware's key table. This intercepts the knob's volume/mute events on your Mac and runs your action instead. It affects volume keys from any keyboard, runs only while GMK67 is open, and needs Accessibility permission.")
                    .font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .padding(10).background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.12)))

            Toggle("Enable custom knob actions (experimental)", isOn: $app.knob.enabled)

            Group {
                actionRow("Turn left", binding: $app.knob.left)
                actionRow("Turn right", binding: $app.knob.right)
                actionRow("Press", binding: $app.knob.press)
            }
            .disabled(!app.knob.enabled)
            .opacity(app.knob.enabled ? 1 : 0.4)

            if app.knob.enabled && !acc {
                HStack {
                    Text("Needs Accessibility permission.").font(.caption).foregroundColor(.orange)
                    Button("Grant…") { HostInput.requestAccessibility() }.controlSize(.small)
                    Button("Re-check") { acc = HostInput.hasAccessibility(); app.refreshHostInput() }.controlSize(.small)
                }
            }
        }
        .onAppear { acc = HostInput.hasAccessibility() }
    }

    private func actionRow(_ label: String, binding: Binding<HostAction>) -> some View {
        HStack {
            Text(label).frame(width: 90, alignment: .leading)
            Picker("", selection: binding) {
                ForEach(HostAction.allCases) { a in Text(a.label).tag(a) }
            }.labelsHidden().frame(width: 200)
        }
    }
}

// MARK: - Profiles section

struct ProfilesSection: View {
    @EnvironmentObject var app: AppState
    @State private var newName = ""
    @State private var renaming: UUID?
    @State private var renameText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Profiles", subtitle: "Save the full look + layout as a preset and switch between them.")

            HStack {
                TextField("New profile name", text: $newName).textFieldStyle(.roundedBorder).frame(width: 200)
                Button("Save current as profile") { app.saveCurrentAsProfile(name: newName); newName = "" }
                Spacer()
            }

            if app.profiles.isEmpty {
                Text("No profiles yet. Set up lighting / per-key / remap, then save it here.")
                    .font(.callout).foregroundColor(.secondary).padding(.top, 4)
            }

            ForEach(app.profiles) { p in
                HStack {
                    Image(systemName: app.activeProfileID == p.id ? "largecircle.fill.circle" : "circle")
                        .foregroundColor(app.activeProfileID == p.id ? .accentColor : .secondary)
                    if renaming == p.id {
                        TextField("Name", text: $renameText, onCommit: {
                            app.renameProfile(p.id, to: renameText); renaming = nil
                        }).textFieldStyle(.roundedBorder).frame(width: 180)
                    } else {
                        Text(p.name).fontWeight(app.activeProfileID == p.id ? .semibold : .regular)
                    }
                    Spacer()
                    Button("Apply") { app.applyProfile(p.id) }.controlSize(.small)
                    Button("Update") { app.activeProfileID = p.id; app.updateActiveProfile() }.controlSize(.small)
                    Button("Rename") { renaming = p.id; renameText = p.name }.controlSize(.small)
                    Button(role: .destructive) { app.deleteProfile(p.id) } label: { Image(systemName: "trash") }
                        .controlSize(.small)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
            }
        }
    }
}

// MARK: - Palettes section

struct PalettesSection: View {
    @EnvironmentObject var app: AppState
    @State private var editing: UUID?
    @State private var colorIdx = 0
    @State private var layout: PaletteLayout = .random

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Palettes", subtitle: "Build color sets. Use them for quick colors, or spread them across the keys.")

            ForEach(app.palettes) { p in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        TextField("Name", text: nameBinding(p)).textFieldStyle(.roundedBorder).frame(width: 160)
                        Spacer()
                        Picker("", selection: $layout) {
                            ForEach(PaletteLayout.allCases) { l in Text(l.label).tag(l) }
                        }.labelsHidden().frame(width: 140)
                        Button("Apply to keyboard") { app.applyPalette(p, layout: layout) }.controlSize(.small)
                        Button(role: .destructive) { app.deletePalette(p.id) } label: { Image(systemName: "trash") }
                            .controlSize(.small)
                    }
                    HStack(spacing: 6) {
                        ForEach(Array(p.colors.enumerated()), id: \.offset) { i, c in
                            RoundedRectangle(cornerRadius: 5).fill(Color(c))
                                .frame(width: 26, height: 26)
                                .overlay(RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(editing == p.id && colorIdx == i ? Color.accentColor : Color.primary.opacity(0.2),
                                                  lineWidth: editing == p.id && colorIdx == i ? 2.5 : 1))
                                .onTapGesture { editing = p.id; colorIdx = i }
                        }
                        Button { addColor(p) } label: { Image(systemName: "plus.circle") }.buttonStyle(.plain)
                        if p.colors.count > 1 {
                            Button { removeColor(p) } label: { Image(systemName: "minus.circle") }.buttonStyle(.plain)
                        }
                    }
                    if editing == p.id, colorIdx < p.colors.count {
                        AdobeColorPicker(rgb: colorBinding(p, colorIdx))
                            .padding(.top, 4)
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
            }

            Button { app.savePalette(Palette(name: "New palette", colors: [RGB(r: 255, g: 0, b: 0)])) } label: {
                Label("Add palette", systemImage: "plus")
            }
        }
    }

    private func nameBinding(_ p: Palette) -> Binding<String> {
        Binding(get: { p.name }, set: { var q = p; q.name = $0; app.savePalette(q) })
    }
    private func colorBinding(_ p: Palette, _ i: Int) -> Binding<RGB> {
        Binding(get: { p.colors.indices.contains(i) ? p.colors[i] : .white },
                set: { var q = p; if q.colors.indices.contains(i) { q.colors[i] = $0; app.savePalette(q) } })
    }
    private func addColor(_ p: Palette) { var q = p; q.colors.append(RGB(r: 255, g: 255, b: 255)); app.savePalette(q); editing = p.id; colorIdx = q.colors.count - 1 }
    private func removeColor(_ p: Palette) {
        guard p.colors.count > 1 else { return }
        var q = p; let i = min(colorIdx, q.colors.count - 1); q.colors.remove(at: i); app.savePalette(q); colorIdx = max(0, i - 1)
    }
}

// MARK: - About / credits

struct AboutSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "About", subtitle: "GMK67 configurator for macOS.")

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: "keyboard.fill").font(.title)
                    VStack(alignment: .leading) {
                        Text("GMK67 Control").font(.headline)
                        Text("Lightweight menu-bar configurator · Swift native").font(.caption).foregroundColor(.secondary)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Made by").font(.caption).foregroundColor(.secondary)
                Text("yung bae").font(.title3).fontWeight(.semibold)
                HStack(spacing: 14) {
                    Link(destination: URL(string: "https://instagram.com/ruination111")!) {
                        Label("ig: ruination111", systemImage: "camera.fill")
                    }
                    Link(destination: URL(string: "https://github.com/thoikochoidau")!) {
                        Label("github: thoikochoidau", systemImage: "chevron.left.forwardslash.chevron.right")
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.06)))

            VStack(alignment: .leading, spacing: 4) {
                Text("Protocol credits").font(.caption).foregroundColor(.secondary)
                Text("Reverse-engineering: bitten-security/zuoya-gmk67 · dogethememe3/gmk67ctl · yasasgit/gmk67-openrgb · rcsn01/GMK-67-Driver.")
                    .font(.caption2).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
    }
}

// MARK: - Device & setup section

struct CheckRow: View {
    let ok: Bool, warn: Bool, title: String, detail: String
    let actionLabel: String?, action: (() -> Void)?
    init(ok: Bool, warn: Bool = false, title: String, detail: String,
         actionLabel: String? = nil, action: (() -> Void)? = nil) {
        self.ok = ok; self.warn = warn; self.title = title; self.detail = detail
        self.actionLabel = actionLabel; self.action = action
    }
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: ok ? "checkmark.circle.fill" : (warn ? "exclamationmark.triangle.fill" : "xmark.circle.fill"))
                .foregroundColor(ok ? .green : (warn ? .orange : .red)).font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.medium)
                Text(detail).font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if let a = action, let l = actionLabel, !ok { Button(l) { a() }.controlSize(.small) }
        }
        .padding(10).background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
    }
}

struct DeviceSection: View {
    @EnvironmentObject var app: AppState
    var c: AppState.Checks { app.checks }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionTitle(title: "Device & Setup", subtitle: "Permissions and connection.")
                Spacer()
                Button { app.runChecks() } label: { Label("Re-check", systemImage: "arrow.clockwise") }
                    .controlSize(.small)
            }

            CheckRow(ok: c.permission, title: "1 · Input Monitoring permission",
                     detail: c.permission ? "Granted." : "macOS blocks keyboard HID until you allow it. Grant, enable “GMK67”, then Quit & Reopen.",
                     actionLabel: "Grant…", action: { app.requestPermission() })
            if !c.permission {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Button("Open Input Monitoring") {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
                        }
                        Button("Quit & Reopen") { app.relaunch() }
                        Button("Re-check") { app.runChecks() }
                    }
                    Text("macOS only applies the permission after the app restarts. If you see more than one “GMK67” in the list, turn them all off, remove them with the “–” button, then Grant again and Quit & Reopen.")
                        .font(.caption2).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.leading, 34)
            }
            CheckRow(ok: c.deviceDetected && c.wired, warn: c.dongleOnly,
                     title: "2 · Connected by USB cable",
                     detail: c.dongleOnly ? "Found on the 2.4 GHz dongle — can't be configured. Use the USB cable."
                        : (c.deviceDetected && c.wired ? "Wired GMK67 detected." : "No GMK67 detected. Connect the USB cable."),
                     actionLabel: "Open settings",
                     action: { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!) })
            CheckRow(ok: c.connected, title: "3 · Talking to the keyboard",
                     detail: c.connected ? "Connected and responding." : "Not responding. Finish 1–2, then Connect.",
                     actionLabel: "Connect", action: { app.connect() })

            Divider().padding(.vertical, 2)
            Toggle("Start at login", isOn: Binding(get: { app.launchAtLogin }, set: { app.setLaunchAtLogin($0) }))
            Toggle("Re-apply saved look on launch", isOn: $app.reapplyOnLaunch)
                .onChange(of: app.reapplyOnLaunch) { _ in app.save() }

            Text("Battery level isn't exposed by the firmware over USB, so it isn't shown. VID 05ac · PID 024f · 64-byte HID feature reports · verified on HFD801.")
                .font(.caption2).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
