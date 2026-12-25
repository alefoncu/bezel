import AppKit
import SwiftUI

/// Bezel's look: a catalogue. Flat paper, ink and hairlines; the only filled rectangle is the plate
/// a watch rests on. Blue is kept for actions, data and selection. Serif for names, never for figures.
/// Every colour adapts to light and dark.
enum Theme {
    /// The page behind every screen.
    static let canvas = dynamic(light: 0xFBFBF9, dark: 0x0F1013)
    /// A recessed area: a secondary column or an input well.
    static let surface = dynamic(light: 0xF4F4F2, dark: 0x16181C)
    static let surfaceRaised = dynamic(light: 0xECEDEF, dark: 0x22252B)
    static let hairline = dynamic(light: 0xE1E3E6, dark: 0x2C2F36)

    static let ink = dynamic(light: 0x12161F, dark: 0xF1F2F4)
    static let ink2 = dynamic(light: 0x545B68, dark: 0xA9AFBA)
    static let ink3 = dynamic(light: 0x666D7A, dark: 0x8A919D)

    /// Blued steel. Readable as text on `canvas` in both appearances.
    static let accent = dynamic(light: 0x1F3F99, dark: 0x93AAFF)
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x0A1130)
    /// Selected and hovered rows.
    static let accentWash = dynamic(light: 0xE9ECF7, dark: 0x1B2243)

    static let overdue = dynamic(light: 0xA8322A, dark: 0xF29080)
    static let soon = dynamic(light: 0x855100, dark: 0xE0A95C)
    static let good = dynamic(light: 0x2B6A3E, dark: 0x86C79A)

    /// The plate under a watch. Light in both appearances: catalogue shots are made for it.
    static let plate = dynamic(light: 0xECEDEF, dark: 0xDCDEE2)
    /// Text and line drawing on the plate.
    static let plateInk = color(0x545B68)

    static let plateRadius: CGFloat = 6
    static let cardRadius: CGFloat = plateRadius
    /// Page margin of every screen.
    static let margin: CGFloat = 32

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
    /// Watch names and screen headings. Nothing else is set in serif.
    static func display(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    /// Big numbers.
    static func figure(_ size: CGFloat) -> Font {
        .system(size: size, weight: .light).monospacedDigit()
    }
}

/// Small spaced capitals: brands.
struct Eyebrow: View {
    let text: String
    var color: Color = Theme.ink2

    init(_ text: String, color: Color = Theme.ink2) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text.localizedUppercase)
            .font(.system(size: 10.5, weight: .semibold))
            .tracking(1.2)
            .foregroundStyle(color)
            .lineLimit(1)
    }
}

/// The thin rule between rows. (Menus keep the system `Divider`.)
struct Hairline: View {
    var body: some View {
        Rectangle().fill(Theme.hairline).frame(height: 1).accessibilityHidden(true)
    }
}

/// The rule that opens a chapter of a page, with its title and an optional note or action.
struct ChapterHeading<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(spacing: Spacing.s) {
            Rectangle().fill(Theme.ink).frame(height: 1)
            HStack(alignment: .firstTextBaseline, spacing: Spacing.m) {
                Text(title).font(.system(size: 13, weight: .semibold)).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                trailing.font(.system(size: 13)).foregroundStyle(Theme.ink2)
            }
        }
    }
}

extension ChapterHeading where Trailing == EmptyView {
    init(_ title: String) {
        self.init(title: title) { EmptyView() }
    }
}

extension View {
    /// A chapter of a page: opened by a rule, never boxed. (`padding` and `radius` are kept for
    /// call sites that still pass them.)
    func cabinetCard(padding: CGFloat = Spacing.l, radius: CGFloat = 0) -> some View {
        self.padding(.top, Spacing.l)
            .padding(.bottom, Spacing.s)
            .overlay(alignment: .top) { Rectangle().fill(Theme.ink).frame(height: 1).accessibilityHidden(true) }
    }

    /// The window background behind a screen.
    func cabinetBackground() -> some View {
        scrollContentBackground(.hidden).background(Theme.canvas)
    }

    /// The plate a watch sits on.
    func watchStage(radius: CGFloat = Theme.plateRadius) -> some View {
        background(Theme.plate)
            .clipShape(.rect(cornerRadius: radius, style: .continuous))
    }
}

/// The app's buttons. One prominent action per screen; the rest are outlined; `link` is text only.
struct CabinetButtonStyle: ButtonStyle {
    var prominent = false
    var isLink = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: controlSize == .small ? 12 : 13, weight: .semibold))
            .foregroundStyle(isLink ? Theme.accent : prominent ? Theme.onAccent : Theme.ink)
            .lineLimit(1)
            .padding(.horizontal, isLink ? 0 : controlSize == .large ? 14 : 10)
            .padding(.vertical, isLink ? 2 : controlSize == .large ? 6 : 4)
            .background(prominent ? Theme.accent : .clear, in: .rect(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(prominent || isLink ? .clear : Theme.hairline))
            .contentShape(.rect(cornerRadius: 6))
            .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == CabinetButtonStyle {
    static var cabinet: CabinetButtonStyle { CabinetButtonStyle() }
    static var cabinetPrimary: CabinetButtonStyle { CabinetButtonStyle(prominent: true) }
    static var cabinetLink: CabinetButtonStyle { CabinetButtonStyle(isLink: true) }
}
