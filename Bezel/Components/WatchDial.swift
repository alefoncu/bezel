import SwiftUI

/// The drawn watch shown when there is no photograph: dial and case take the colours recorded for
/// the watch, so a collection without photos still looks like a collection.
struct WatchDial: View {
    var dialDescription: String? = nil
    var caseMaterial: String? = nil

    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            guard side > 0 else { return }
            let unit = side / 100
            context.translateBy(x: (size.width - side) / 2, y: (size.height - side) / 2)
            let centre = CGPoint(x: 50 * unit, y: 50 * unit)
            let metal = Self.caseColor(caseMaterial)

            func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect {
                CGRect(x: x * unit, y: y * unit, width: w * unit, height: h * unit)
            }
            func circle(_ radius: Double) -> Path {
                Path(ellipseIn: CGRect(x: centre.x - radius * unit, y: centre.y - radius * unit,
                                       width: radius * 2 * unit, height: radius * 2 * unit))
            }
            let dial = Self.dialColor(dialDescription)
            let shine = Gradient(colors: [metal.mix(with: .white, by: 0.45), metal, metal.mix(with: .black, by: 0.35),
                                          metal.mix(with: .white, by: 0.2)])
            let diagonal = GraphicsContext.Shading.linearGradient(
                shine, startPoint: CGPoint(x: 18 * unit, y: 12 * unit), endPoint: CGPoint(x: 82 * unit, y: 88 * unit))

            // Bracelet: tapered, with a brushed outer link and a polished centre.
            for top in [true, false] {
                for index in 0..<4 {
                    let inset = Double(3 - index) * 1.1
                    let y = top ? 1.5 + Double(index) * 5.6 : 93.3 - Double(index) * 5.6
                    let link = rect(34 + inset, y, 32 - inset * 2, 5.1)
                    context.fill(Path(roundedRect: link, cornerRadius: 1.1 * unit), with: .color(metal.mix(with: .black, by: 0.3)))
                    context.fill(Path(roundedRect: rect(43 + inset / 3, y, 14 - inset * 2 / 3, 5.1), cornerRadius: 1.1 * unit),
                                 with: .color(metal.mix(with: .white, by: 0.08)))
                }
            }
            // Lugs.
            for (x, y) in [(27.0, 14.0), (63.0, 14.0), (27.0, 68.0), (63.0, 68.0)] {
                context.fill(Path(roundedRect: rect(x, y, 10, 18), cornerRadius: 4 * unit), with: diagonal)
            }
            // Crown.
            context.fill(Path(roundedRect: rect(85, 44.5, 6.5, 11), cornerRadius: 1.8 * unit), with: diagonal)
            // Case, bezel and dial.
            context.fill(circle(37), with: diagonal)
            context.fill(circle(34), with: .color(metal.mix(with: .black, by: 0.45)))
            context.fill(circle(33.2), with: .linearGradient(
                shine, startPoint: CGPoint(x: 80 * unit, y: 20 * unit), endPoint: CGPoint(x: 24 * unit, y: 82 * unit)))
            context.fill(circle(30.4), with: .color(.black.opacity(0.55)))
            context.fill(circle(29.6), with: .radialGradient(
                Gradient(colors: [dial.color.mix(with: .white, by: 0.22), dial.color, dial.color.mix(with: .black, by: 0.3)]),
                center: CGPoint(x: 41 * unit, y: 36 * unit), startRadius: 0, endRadius: 48 * unit))
            let marks: Color = dial.isLight ? .black.opacity(0.78) : .white.opacity(0.92)

            func line(angle: Double, from inner: Double, to outer: Double, width: Double, color: Color) {
                let radians = angle * .pi / 180
                var path = Path()
                path.move(to: CGPoint(x: centre.x + sin(radians) * inner * unit, y: centre.y - cos(radians) * inner * unit))
                path.addLine(to: CGPoint(x: centre.x + sin(radians) * outer * unit, y: centre.y - cos(radians) * outer * unit))
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width * unit, lineCap: .round))
            }
            for minute in 0..<60 where minute % 5 != 0 {
                line(angle: Double(minute) * 6, from: 27.3, to: 28.4, width: 0.3, color: marks.opacity(0.6))
            }
            for hour in 0..<12 {
                let angle = Double(hour) * 30
                if hour % 3 == 0 {
                    line(angle: angle, from: 21.5, to: 26.5, width: 2.4, color: marks)
                } else {
                    line(angle: angle, from: 23.8, to: 26.6, width: 1.5, color: marks)
                }
            }
            // 10:10, the watchmaker's pose.
            var shadowed = context
            shadowed.addFilter(.shadow(color: .black.opacity(0.35), radius: 1.2 * unit, x: 0.6 * unit, y: 0.9 * unit))
            func hand(angle: Double, length: Double, width: Double, color: Color) {
                let radians = angle * .pi / 180
                let along = CGVector(dx: sin(radians), dy: -cos(radians))
                let across = CGVector(dx: -along.dy, dy: along.dx)
                func point(_ l: Double, _ w: Double) -> CGPoint {
                    CGPoint(x: centre.x + (along.dx * l + across.dx * w) * unit, y: centre.y + (along.dy * l + across.dy * w) * unit)
                }
                var path = Path()
                path.move(to: point(-3, -width / 2.6))
                path.addLine(to: point(length * 0.8, -width / 2))
                path.addLine(to: point(length, 0))
                path.addLine(to: point(length * 0.8, width / 2))
                path.addLine(to: point(-3, width / 2.6))
                path.closeSubpath()
                shadowed.fill(path, with: .color(color))
            }
            let secondHand = Theme.color(0x5E97EE)
            hand(angle: 305, length: 17, width: 3.4, color: marks)
            hand(angle: 60, length: 25, width: 2.4, color: marks)
            hand(angle: 200, length: 26, width: 0.8, color: secondHand)
            shadowed.fill(circle(2.3), with: .color(secondHand))
            context.fill(circle(0.8), with: .color(.black.opacity(0.6)))
        }
        .accessibilityHidden(true)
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
