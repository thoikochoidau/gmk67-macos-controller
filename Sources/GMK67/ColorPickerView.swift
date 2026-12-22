import SwiftUI

// MARK: - HSV model & conversions

struct HSV: Equatable {
    var h: Double // 0..360
    var s: Double // 0..1
    var v: Double // 0..1

    static func from(_ rgb: RGB) -> HSV {
        let r = Double(rgb.r) / 255, g = Double(rgb.g) / 255, b = Double(rgb.b) / 255
        let mx = max(r, g, b), mn = min(r, g, b)
        let d = mx - mn
        var h = 0.0
        if d != 0 {
            if mx == r { h = (g - b) / d }
            else if mx == g { h = (b - r) / d + 2 }
            else { h = (r - g) / d + 4 }
            h *= 60
            if h < 0 { h += 360 }
        }
        let s = mx == 0 ? 0 : d / mx
        return HSV(h: h, s: s, v: mx)
    }

    var rgb: RGB {
        let c = v * s
        let x = c * (1 - abs((h / 60).truncatingRemainder(dividingBy: 2) - 1))
        let m = v - c
        var r = 0.0, g = 0.0, b = 0.0
        switch h {
        case 0..<60:    (r, g, b) = (c, x, 0)
        case 60..<120:  (r, g, b) = (x, c, 0)
        case 120..<180: (r, g, b) = (0, c, x)
        case 180..<240: (r, g, b) = (0, x, c)
        case 240..<300: (r, g, b) = (x, 0, c)
        default:        (r, g, b) = (c, 0, x)
        }
        return RGB(r: Int(round((r + m) * 255)),
                   g: Int(round((g + m) * 255)),
                   b: Int(round((b + m) * 255)))
    }
}

// MARK: - Adobe-style color picker

/// A self-contained HSV picker: saturation/brightness plane + hue slider +
/// hex & RGB fields + swatches. Binds to an `RGB` value and calls `onChange`
/// live while dragging (so lighting can apply in real time).
struct AdobeColorPicker: View {
    @Binding var rgb: RGB
    var onChange: ((RGB) -> Void)? = nil

    @State private var hsv = HSV(h: 0, s: 1, v: 1)
    @State private var hexText = ""
    @State private var syncing = false

    private let swatches: [RGB] = [
        RGB(r: 255, g: 255, b: 255), RGB(r: 255, g: 0, b: 0), RGB(r: 255, g: 128, b: 0),
        RGB(r: 255, g: 255, b: 0), RGB(r: 0, g: 255, b: 0), RGB(r: 0, g: 255, b: 255),
        RGB(r: 0, g: 128, b: 255), RGB(r: 0, g: 0, b: 255), RGB(r: 170, g: 0, b: 255),
        RGB(r: 255, g: 0, b: 170),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                svPlane
                hueSlider
                preview
            }
            fields
            swatchRow
        }
        .onAppear { pull() }
        .onChange(of: rgb) { _ in if !syncing { pull() } }
    }

    // Saturation (x) / Value (y) plane for the current hue.
    private var svPlane: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .topLeading) {
                Rectangle().fill(Color(hue: hsv.h / 360, saturation: 1, brightness: 1))
                LinearGradient(colors: [.white, .clear], startPoint: .leading, endPoint: .trailing)
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                Circle()
                    .strokeBorder(Color.white, lineWidth: 2)
                    .background(Circle().strokeBorder(Color.black.opacity(0.4), lineWidth: 3))
                    .frame(width: 12, height: 12)
                    .position(x: hsv.s * w, y: (1 - hsv.v) * h)
                    .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                hsv.s = min(max(g.location.x / w, 0), 1)
                hsv.v = 1 - min(max(g.location.y / h, 0), 1)
                push()
            })
        }
        .frame(width: 180, height: 140)
    }

    private var hueSlider: some View {
        GeometryReader { geo in
            let h = geo.size.height
            ZStack(alignment: .top) {
                LinearGradient(
                    colors: stride(from: 0.0, through: 1.0, by: 1.0 / 6.0).map {
                        Color(hue: $0, saturation: 1, brightness: 1)
                    },
                    startPoint: .top, endPoint: .bottom)
                Capsule()
                    .strokeBorder(Color.white, lineWidth: 2)
                    .background(Capsule().strokeBorder(Color.black.opacity(0.4), lineWidth: 3))
                    .frame(height: 8)
                    .padding(.horizontal, -2)
                    .position(x: geo.size.width / 2, y: (hsv.h / 360) * h)
                    .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                hsv.h = min(max(g.location.y / h, 0), 1) * 360
                push()
            })
        }
        .frame(width: 22, height: 140)
    }

    private var preview: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(Color(rgb))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(0.15)))
            .frame(width: 44, height: 140)
    }

    private var fields: some View {
        HStack(spacing: 8) {
            Text("#").foregroundColor(.secondary)
            TextField("RRGGBB", text: $hexText, onCommit: commitHex)
                .textFieldStyle(.roundedBorder).frame(width: 90)
                .font(.system(.body, design: .monospaced))
            Spacer()
            numField("R", get: { rgb.r }, set: { setComp(r: $0) })
            numField("G", get: { rgb.g }, set: { setComp(g: $0) })
            numField("B", get: { rgb.b }, set: { setComp(b: $0) })
        }
    }

    private func numField(_ label: String, get: @escaping () -> Int, set: @escaping (Int) -> Void) -> some View {
        VStack(spacing: 1) {
            Text(label).font(.caption2).foregroundColor(.secondary)
            TextField("", value: Binding(
                get: { get() },
                set: { set(min(max($0, 0), 255)) }
            ), formatter: NumberFormatter())
            .textFieldStyle(.roundedBorder).frame(width: 42)
            .multilineTextAlignment(.center)
        }
    }

    private var swatchRow: some View {
        HStack(spacing: 6) {
            ForEach(Array(swatches.enumerated()), id: \.offset) { _, s in
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(s))
                    .frame(width: 20, height: 20)
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.primary.opacity(0.15)))
                    .onTapGesture { rgb = s; hsv = HSV.from(s); push(fromSwatch: true) }
            }
        }
    }

    // MARK: sync

    private func pull() {
        hsv = HSV.from(rgb)
        hexText = hex(rgb)
    }

    private func push(fromSwatch: Bool = false) {
        syncing = true
        let out = fromSwatch ? rgb : hsv.rgb
        rgb = out
        hexText = hex(out)
        onChange?(out)
        DispatchQueue.main.async { syncing = false }
    }

    private func setComp(r: Int? = nil, g: Int? = nil, b: Int? = nil) {
        var v = rgb
        if let r { v.r = r }; if let g { v.g = g }; if let b { v.b = b }
        rgb = v; hsv = HSV.from(v); push(fromSwatch: true)
    }

    private func commitHex() {
        var s = hexText.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let n = UInt32(s, radix: 16) else { pull(); return }
        let v = RGB(r: Int((n >> 16) & 0xff), g: Int((n >> 8) & 0xff), b: Int(n & 0xff))
        rgb = v; hsv = HSV.from(v); push(fromSwatch: true)
    }

    private func hex(_ c: RGB) -> String { String(format: "%02X%02X%02X", c.r, c.g, c.b) }
}
