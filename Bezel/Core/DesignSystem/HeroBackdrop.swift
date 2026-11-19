import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

/// The part of the day, used to tint the app's hero areas like a sky.
enum DayPhase: CaseIterable {
    case dawn, day, dusk, night

    init(date: Date = .now, calendar: Calendar = .current) {
        switch calendar.component(.hour, from: date) {
        case 5..<9: self = .dawn
        case 9..<17: self = .day
        case 17..<21: self = .dusk
        default: self = .night
        }
    }

    /// Three colours, top to bottom.
    var palette: [Color] {
        switch self {
        case .dawn: [Color(red: 0.98, green: 0.78, blue: 0.62), Color(red: 0.95, green: 0.62, blue: 0.66), Color(red: 0.55, green: 0.60, blue: 0.85)]
        case .day: [Color(red: 0.55, green: 0.78, blue: 0.98), Color(red: 0.62, green: 0.85, blue: 0.95), Color(red: 0.80, green: 0.92, blue: 0.98)]
        case .dusk: [Color(red: 0.98, green: 0.62, blue: 0.40), Color(red: 0.80, green: 0.42, blue: 0.62), Color(red: 0.32, green: 0.28, blue: 0.62)]
        case .night: [Color(red: 0.10, green: 0.14, blue: 0.34), Color(red: 0.20, green: 0.20, blue: 0.48), Color(red: 0.35, green: 0.28, blue: 0.56)]
        }
    }
}

/// A slowly drifting mesh gradient: the sky for the time of day, mixed with the colour of a watch's dial.
/// Static when motion is reduced.
struct HeroBackdrop: View {
    var tint: Color?
    var phase: DayPhase = DayPhase()

    var body: some View {
        MotionReader { allowed in
            TimelineView(.animation(minimumInterval: 1.0 / 15.0, paused: !allowed)) { context in
                let t = allowed ? Float(context.date.timeIntervalSinceReferenceDate) : 0
                MeshGradient(width: 3, height: 3, points: points(at: t), colors: colors)
            }
        }
        .opacity(0.42)
        .mask(LinearGradient(colors: [.black, .black.opacity(0.0)], startPoint: .top, endPoint: .bottom))
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var colors: [Color] {
        let sky = phase.palette
        func mixed(_ color: Color, _ amount: Double) -> Color {
            guard let tint else { return color }
            return color.mix(with: tint, by: amount)
        }
        return [
            mixed(sky[0], 0.25), mixed(sky[0], 0.45), mixed(sky[0], 0.25),
            mixed(sky[1], 0.55), mixed(sky[1], 0.75), mixed(sky[1], 0.55),
            mixed(sky[2], 0.35), mixed(sky[2], 0.55), mixed(sky[2], 0.35),
        ]
    }

    private func points(at t: Float) -> [SIMD2<Float>] {
        func drift(_ x: Float, _ y: Float, _ phase: Float) -> SIMD2<Float> {
            SIMD2(x + 0.05 * sin(t * 0.35 + phase), y + 0.05 * cos(t * 0.30 + phase))
        }
        return [
            [0, 0], [0.5, 0], [1, 0],
            [0, 0.5], drift(0.5, 0.5, 1.2), [1, 0.5],
            [0, 1], [0.5, 1], [1, 1],
        ]
    }
}

/// Averages an image to one colour: the dial colour that tints a watch's hero area.
enum DominantColor {
    private static let context = CIContext(options: [.workingColorSpace: NSNull()])

    static func average(of image: CGImage) -> Color? {
        let input = CIImage(cgImage: image)
        let filter = CIFilter.areaAverage()
        filter.inputImage = input
        filter.extent = input.extent
        guard let output = filter.outputImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        context.render(output, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                       format: .RGBA8, colorSpace: nil)
        return Color(.sRGB, red: Double(pixel[0]) / 255, green: Double(pixel[1]) / 255, blue: Double(pixel[2]) / 255)
    }
}

/// `HeroBackdrop` tinted by a watch photo's average colour.
struct DialBackdrop: View {
    let fileName: String?
    @Environment(\.services) private var services
    @State private var tint: Color?

    var body: some View {
        HeroBackdrop(tint: tint)
            .task(id: fileName) {
                guard let fileName else { tint = nil; return }
                let storage = services.imageStorage
                tint = await Task.detached(priority: .utility) {
                    storage.thumbnail(fileName: fileName, maxPixelSize: 64).flatMap(DominantColor.average(of:))
                }.value
            }
    }
}
