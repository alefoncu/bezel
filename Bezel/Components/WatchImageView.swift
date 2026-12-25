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
    /// Named on the plate when there is no photo at all.
    var brand: String? = nil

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
                    let inset = min(proxy.size.width, proxy.size.height) * 0.09
                    Group {
                        if let image {
                            if catalogSource != nil {
                                // Catalogue shots are cut out: show the whole watch, standing on the plate.
                                Image(decorative: image, scale: 1)
                                    .resizable()
                                    .scaledToFit()
                                    .shadow(color: .black.opacity(0.18), radius: inset * 1.2, y: inset * 0.8)
                                    .padding(inset)
                            } else {
                                Image(decorative: image, scale: 1)
                                    .resizable()
                                    .scaledToFill()
                            }
                        } else {
                            WatchDial(dialDescription: dialDescription ?? identity?.dial, caseMaterial: caseMaterial,
                                      brand: brand ?? identity?.brand, reference: identity?.reference)
                                .padding(inset)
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
                        .foregroundStyle(Theme.plateInk)
                        .tint(Theme.plateInk)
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
                let raw = photo.image
                let trimmed = await Task.detached(priority: .userInitiated) { raw.trimmingTransparentMargins() }.value
                guard !Task.isCancelled else { return }
                image = trimmed
                catalogSource = photo.source
            }
    }
}

extension CGImage {
    /// Cut-out catalogue shots carry different amounts of empty border; without it every watch is
    /// drawn at the same scale.
    nonisolated func trimmingTransparentMargins() -> CGImage {
        switch alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: return self
        default: break
        }
        guard width > 0, height > 0 else { return self }
        var alpha = [UInt8](repeating: 0, count: width * height)
        let drawn = alpha.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return false }
            context.draw(self, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return self }
        var minX = width, maxX = -1, minY = height, maxY = -1
        for y in 0..<height {
            for x in 0..<width where alpha[y * width + x] > 12 {
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX > minX, maxY > minY else { return self }
        return cropping(to: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)) ?? self
    }
}
