import AppKit
import SwiftUI

/// Bezel's look: a watch cabinet. Midnight blue (or cool white), one blue accent, serif for
/// names and big figures. Every colour adapts to light and dark.
enum Theme {
    static let canvas = dynamic(light: 0xF1F5FA, dark: 0x0B111E)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x131B2C)
    static let surfaceRaised = dynamic(light: 0xE6EDF7, dark: 0x1D273D)
    static let hairline = dynamic(light: 0xD5DFEE, dark: 0x2A3753)
    /// Light blue in the dark, deep blue in the light; both readable as text on `canvas` and `surface`.
    static let accent = dynamic(light: 0x1D55A6, dark: 0x8DB8F7)
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x07152C)

    static let overdue = dynamic(light: 0xB3352B, dark: 0xEC7A68)
    static let soon = dynamic(light: 0x8F5700, dark: 0xE3A857)
    static let good = dynamic(light: 0x2D7040, dark: 0x86C694)

    static let stageCentre = dynamic(light: 0xFFFFFF, dark: 0x2D3B5A)
    static let stageEdge = dynamic(light: 0xE2EAF6, dark: 0x111928)

    static let cardRadius: CGFloat = 18

    static func nsColor(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }

    static func color(_ hex: UInt32) -> Color { Color(nsColor: nsColor(hex)) }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        let lightColor = nsColor(light), darkColor = nsColor(dark)
        return Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? darkColor : lightColor
        })
    }
}

extension Font {
    /// Watch names, screen headings.
    static func display(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    /// Big numbers.
    static func figure(_ size: CGFloat) -> Font {
        .system(size: size, weight: .medium, design: .serif).monospacedDigit()
    }
}

/// Small spaced capitals: brands and group labels.
struct Eyebrow: View {
    let text: String
    var color: Color = .secondary

    init(_ text: String, color: Color = .secondary) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text.localizedUppercase)
            .font(.system(size: 11, weight: .semibold))
            .tracking(1.4)
            .foregroundStyle(color)
            .lineLimit(1)
    }
}

extension View {
    /// The standard raised panel.
    func cabinetCard(padding: CGFloat = Spacing.l + Spacing.xs, radius: CGFloat = Theme.cardRadius) -> some View {
        self.padding(padding)
            .background(Theme.surface, in: .rect(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.hairline))
    }

    /// The window background behind a screen.
    func cabinetBackground() -> some View {
        scrollContentBackground(.hidden).background(Theme.canvas)
    }

    /// The lit backdrop a watch sits on.
    func watchStage(radius: CGFloat = 12) -> some View {
        background {
            GeometryReader { proxy in
                RadialGradient(colors: [Theme.stageCentre, Theme.stageEdge], center: UnitPoint(x: 0.5, y: 0.4),
                               startRadius: 0, endRadius: max(proxy.size.width, proxy.size.height) * 0.72)
            }
        }
        .clipShape(.rect(cornerRadius: radius, style: .continuous))
    }
}

struct CabinetButtonStyle: ButtonStyle {
    var prominent = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: controlSize == .large ? 13 : 12, weight: .semibold))
            .foregroundStyle(prominent ? Theme.onAccent : Color.primary)
            .lineLimit(1)
            .padding(.horizontal, controlSize == .large ? 18 : 12)
            .padding(.vertical, controlSize == .large ? 8 : 5)
            .background(prominent ? Theme.accent : Theme.surfaceRaised, in: .capsule)
            .overlay(Capsule().strokeBorder(prominent ? .clear : Theme.hairline))
            .contentShape(.capsule)
            .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == CabinetButtonStyle {
    static var cabinet: CabinetButtonStyle { CabinetButtonStyle() }
    static var cabinetPrimary: CabinetButtonStyle { CabinetButtonStyle(prominent: true) }
}
