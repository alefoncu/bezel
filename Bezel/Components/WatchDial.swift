import SwiftUI

/// The drawn watch shown when there is no photograph: dial and case take the colours recorded for
/// the watch, so a collection without photos still looks like a collection.
struct WatchDial: View {
    var dialDescription: String? = nil
    var caseMaterial: String? = nil
    /// Shown in the middle of the drawing; only its initial when the plate is small.
    var brand: String? = nil
    var reference: String? = nil

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                if side >= 64 {
                    Outline()
                        .stroke(Theme.plateInk.opacity(0.4), lineWidth: 1)
                        .frame(width: side, height: side)
                }
                VStack(spacing: side * 0.02) {
                    if let brand, !brand.isEmpty {
                        Text(side < 130 ? String(brand.prefix(1)) : brand)
                            .font(.display(max(11, side * (side < 130 ? 0.3 : 0.065))))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.6)
                    }
                    if side >= 140, let reference, !reference.isEmpty {
                        Text(reference)
                            .font(.system(size: max(9, side * 0.032), design: .monospaced))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                }
                .foregroundStyle(Theme.plateInk)
                .frame(width: side * (side < 130 ? 0.8 : 0.44))
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .accessibilityHidden(true)
    }

    /// Case, bezel, lugs, crown and the start of the strap.
    private struct Outline: Shape {
        func path(in rect: CGRect) -> Path {
            let u = min(rect.width, rect.height) / 100
            let c = CGPoint(x: rect.midX, y: rect.midY)
            func circle(_ r: Double) -> CGRect { CGRect(x: c.x - r * u, y: c.y - r * u, width: r * 2 * u, height: r * 2 * u) }
            var path = Path()
            path.addEllipse(in: circle(33))
            path.addEllipse(in: circle(28))
            for (dx, dy) in [(-1.0, -1.0), (1, -1), (-1, 1), (1, 1)] {
                // A lug leaving the case, and the strap edge running out of it.
                path.move(to: CGPoint(x: c.x + dx * 22 * u, y: c.y + dy * 24.6 * u))
                path.addLine(to: CGPoint(x: c.x + dx * 19 * u, y: c.y + dy * 39 * u))
                path.addLine(to: CGPoint(x: c.x + dx * 14 * u, y: c.y + dy * 39 * u))
                path.addLine(to: CGPoint(x: c.x + dx * 13 * u, y: c.y + dy * 30.4 * u))
                path.move(to: CGPoint(x: c.x + dx * 14 * u, y: c.y + dy * 39 * u))
                path.addLine(to: CGPoint(x: c.x + dx * 13 * u, y: c.y + dy * 49 * u))
            }
            path.addRoundedRect(in: CGRect(x: c.x + 33 * u, y: c.y - 5 * u, width: 5 * u, height: 10 * u),
                                cornerSize: CGSize(width: 1.5 * u, height: 1.5 * u))
            return path
        }
    }

    static func dialColor(_ description: String?) -> (color: Color, isLight: Bool) {
        let text = (description ?? "").lowercased()
        func has(_ words: String...) -> Bool { words.contains { text.contains($0) } }
        if has("green", "verde") { return (Theme.color(0x1E5A40), false) }
        if has("blue", "azul") { return (Theme.color(0x1F3D6B), false) }
        if has("grey", "gray", "gris", "slate") { return (Theme.color(0x4B4C50), false) }
        if has("white", "blanc", "opaline") { return (Theme.color(0xE9E6DE), true) }
        if has("silver", "plata") { return (Theme.color(0xC9CACC), true) }
        if has("champagne", "champán", "gold", "oro", "cream", "crema", "ivory") { return (Theme.color(0xD8C595), true) }
        if has("red", "rojo", "burgundy", "burdeos") { return (Theme.color(0x6A1F27), false) }
        if has("brown", "marrón", "chocolate") { return (Theme.color(0x4A3124), false) }
        if has("salmon", "salmón", "pink", "rosa") { return (Theme.color(0xD59C82), true) }
        return (Theme.color(0x1A1A1C), false)
    }

    static func caseColor(_ material: String?) -> Color {
        let text = (material ?? "").lowercased()
        // Two-tone and white gold read as steel.
        if text.contains("white gold") || text.contains("oro blanco") || text.contains("steel") || text.contains("acero") {
            return Theme.color(0xB9B7B2)
        }
        if text.contains("rose") || text.contains("rosa") || text.contains("everose") { return Theme.color(0xC9947A) }
        if text.contains("gold") || text.contains("oro") || text.contains("bronze") || text.contains("bronce") { return Theme.color(0xC6A45E) }
        if text.contains("titan") { return Theme.color(0x8E8D89) }
        if text.contains("ceramic") || text.contains("cerámica") || text.contains("carbon") { return Theme.color(0x3A3A3C) }
        return Theme.color(0xB9B7B2)
    }
}
