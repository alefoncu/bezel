import SwiftUI

/// Shows a watch's stored photograph, or the neutral placeholder when it has none or the file
/// is missing. Fills whatever size it is given and clips to it.
struct WatchImageView: View {
    let fileName: String?
    /// Longest side, in pixels, to decode. Keep close to the on-screen size ×2.
    var maxPixelSize = 600
    var identity: WatchIdentity? = nil
    var showsCatalogCredit = false

    @Environment(\.services) private var services
    @State private var image: CGImage?
    @State private var catalogSource: URL?

    private struct ImageRequest: Hashable {
        let fileName: String?
        let identity: WatchIdentity?
        let maxPixelSize: Int
    }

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
            .overlay(alignment: .bottomTrailing) {
                if showsCatalogCredit, let catalogSource {
                    Link("Catalog photo · Dials", destination: catalogSource)
                        .font(.caption2)
                        .padding(5)
                        .background(.regularMaterial, in: .rect(cornerRadius: 5))
                        .padding(5)
                }
            }
            .task(id: ImageRequest(fileName: fileName, identity: identity, maxPixelSize: maxPixelSize)) {
                image = nil
                catalogSource = nil
                if let fileName {
                    let storage = services.imageStorage
                    let size = maxPixelSize
                    let local = await Task.detached(priority: .userInitiated) {
                        storage.thumbnail(fileName: fileName, maxPixelSize: size)
                    }.value
                    guard !Task.isCancelled else { return }
                    if let local {
                        image = local
                        return
                    }
                }
                guard let identity, !AppRuntime.isRunningTests,
                      let photo = try? await services.marketData.catalogPhoto(for: identity, maxPixelSize: maxPixelSize),
                      !Task.isCancelled else { return }
                image = photo.image
                catalogSource = photo.source
            }
    }
}
