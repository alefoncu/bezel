import SwiftUI

/// A watch on its lit stage: the owner's photograph when there is one, otherwise the catalogue photo,
/// otherwise a drawn dial in the watch's own colours. Fills whatever size it is given.
struct WatchImageView: View {
    let fileName: String?
    /// Longest side, in pixels, to decode. Keep close to the on-screen size ×2.
    var maxPixelSize = 600
    var identity: WatchIdentity? = nil
    var showsCatalogCredit = false
    /// Recorded dial and case, used to draw the watch when there is no photo.
    var dialDescription: String? = nil
    var caseMaterial: String? = nil

    @Environment(\.services) private var services
    @State private var image: CGImage?
    @State private var catalogSource: URL?

    private struct ImageRequest: Hashable {
        let fileName: String?
        let identity: WatchIdentity?
        let maxPixelSize: Int
    }

    var body: some View {
        Color.clear
            .overlay {
                GeometryReader { proxy in
                    let inset = min(proxy.size.width, proxy.size.height) * 0.06
                    Group {
                        if let image {
                            if catalogSource != nil {
                                // Catalogue shots are cut out: show the whole watch, floating.
                                Image(decorative: image, scale: 1)
                                    .resizable()
                                    .scaledToFit()
                                    .shadow(color: .black.opacity(0.28), radius: inset * 0.9, y: inset * 0.6)
                                    .padding(inset)
                            } else {
                                Image(decorative: image, scale: 1)
                                    .resizable()
                                    .scaledToFill()
                            }
                        } else {
                            WatchDial(dialDescription: dialDescription ?? identity?.dial, caseMaterial: caseMaterial)
                                .shadow(color: .black.opacity(0.28), radius: inset * 0.9, y: inset * 0.6)
                                .padding(inset * 1.6)
                        }
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                }
            }
            .watchStage(radius: 0)
            .accessibilityHidden(true)
            .overlay(alignment: .bottomTrailing) {
                if showsCatalogCredit, let catalogSource {
                    Link("Catalog photo · Dials", destination: catalogSource)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(8)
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
