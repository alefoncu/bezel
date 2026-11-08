import SwiftUI

/// Shows a watch's stored photograph, or the neutral placeholder when it has none or the file
/// is missing. Fills whatever size it is given and clips to it.
struct WatchImageView: View {
    let fileName: String?
    /// Longest side, in pixels, to decode. Keep close to the on-screen size ×2.
    var maxPixelSize = 600

    @Environment(\.services) private var services
    @State private var image: CGImage?

    var body: some View {
        Rectangle()
            .fill(.quaternary)
            .overlay {
                if let image {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "watch.analog")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(.secondary)
                }
            }
            .clipped()
            .accessibilityHidden(true)
            .task(id: fileName) {
                guard let fileName else { image = nil; return }
                let storage = services.imageStorage
                let size = maxPixelSize
                image = await Task.detached(priority: .userInitiated) {
                    storage.thumbnail(fileName: fileName, maxPixelSize: size)
                }.value
            }
    }
}
