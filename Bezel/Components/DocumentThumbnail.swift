import QuickLookThumbnailing
import SwiftUI

/// A Quick Look thumbnail of a stored file, with a plain icon while loading or if none can be made.
struct DocumentThumbnail: View {
    let url: URL?
    var size: CGFloat = 32
    var fallbackSymbol = "doc"

    @State private var image: CGImage?

    var body: some View {
        RoundedRectangle(cornerRadius: size > 60 ? 8 : 4, style: .continuous)
            .fill(.quaternary)
            .overlay(alignment: .top) {
                if let image {
                    Image(decorative: image, scale: 2).resizable().scaledToFill()
                } else {
                    Image(systemName: fallbackSymbol).foregroundStyle(.secondary).font(.system(size: size * 0.45))
                }
            }
            .clipShape(.rect(cornerRadius: size > 60 ? 8 : 4, style: .continuous))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
            .task(id: url) {
                guard let url else { image = nil; return }
                let request = QLThumbnailGenerator.Request(
                    fileAt: url, size: CGSize(width: size, height: size), scale: 2, representationTypes: .thumbnail
                )
                image = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).cgImage
            }
    }
}
