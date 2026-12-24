import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ImageStorageError: LocalizedError {
    case unreadableImage
    case writeFailed

    var errorDescription: String? {
        switch self {
        case .unreadableImage: loc("The file isn't an image this app can read.")
        case .writeFailed: loc("The image couldn't be saved. Check that your disk has free space.")
        }
    }
}

/// Where watch photographs live. The database stores only file names; image bytes never go in SwiftData.
protocol ImageStorage: Sendable {
    /// Normalises (orientation, size, JPEG) and stores the image; returns the stored file name.
    func store(imageData: Data) throws -> String
    func delete(fileName: String)
    func fileURL(for fileName: String) -> URL
    /// A downsampled image no larger than `maxPixelSize` on its longest side, or `nil` if the file is missing.
    func thumbnail(fileName: String, maxPixelSize: Int) -> CGImage?
}

/// Stores images as JPEGs in a folder in Application Support, downsampled on import so large
/// camera originals don't bloat storage or slow the UI.
final class FileImageStorage: ImageStorage, @unchecked Sendable {
    static let maxStoredPixelSize = 2400

    let directory: URL
    private let cache = NSCache<NSString, CGImage>()
    /// Sizes cached per file, so `delete` can evict them.
    private let cachedSizes = NSCache<NSString, NSMutableSet>()

    init(directory: URL) {
        self.directory = directory
        cache.countLimit = 200
        // Bound by decoded bytes, not just count: 600 px thumbnails are ~1.4 MB each.
        cache.totalCostLimit = 96 * 1024 * 1024
    }

    static var defaultDirectory: URL {
        URL.applicationSupportDirectory.appending(path: "Chronocomparador/Images", directoryHint: .isDirectory)
    }

    func fileURL(for fileName: String) -> URL {
        directory.appending(path: fileName, directoryHint: .notDirectory)
    }

    func store(imageData: Data) throws -> String {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              CGImageSourceGetCount(source) > 0,
              Self.isImageType(CGImageSourceGetType(source)),
              let image = Self.downsample(source, maxPixelSize: Self.maxStoredPixelSize)
        else { throw ImageStorageError.unreadableImage }

        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            throw ImageStorageError.writeFailed
        }

        let fileName = "\(UUID().uuidString).jpg"
        guard let destination = CGImageDestinationCreateWithURL(
            fileURL(for: fileName) as CFURL, UTType.jpeg.identifier as CFString, 1, nil
        ) else { throw ImageStorageError.writeFailed }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw ImageStorageError.writeFailed }
        return fileName
    }

    func delete(fileName: String) {
        try? FileManager.default.removeItem(at: fileURL(for: fileName))
        let name = fileName as NSString
        if let sizes = cachedSizes.object(forKey: name) {
            for size in sizes { cache.removeObject(forKey: "\(fileName)#\(size)" as NSString) }
            cachedSizes.removeObject(forKey: name)
        }
    }

    func thumbnail(fileName: String, maxPixelSize: Int) -> CGImage? {
        let key = "\(fileName)#\(maxPixelSize)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let source = CGImageSourceCreateWithURL(fileURL(for: fileName) as CFURL, nil),
              let image = Self.downsample(source, maxPixelSize: maxPixelSize)
        else { return nil }
        cache.setObject(image, forKey: key, cost: image.bytesPerRow * image.height)
        let name = fileName as NSString
        let sizes = cachedSizes.object(forKey: name) ?? NSMutableSet()
        sizes.add(maxPixelSize)
        cachedSizes.setObject(sizes, forKey: name)
        return image
    }

    /// ImageIO can also open some non-image containers (a PDF's first page); a photo must be a real image.
    private static func isImageType(_ identifier: CFString?) -> Bool {
        guard let identifier, let type = UTType(identifier as String) else { return false }
        return type.conforms(to: .image)
    }

    /// Scales down only; never enlarges a small image.
    private static func downsample(_ source: CGImageSource, maxPixelSize: Int) -> CGImage? {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let width = properties?[kCGImagePropertyPixelWidth] as? Int ?? maxPixelSize
        let height = properties?[kCGImagePropertyPixelHeight] as? Int ?? maxPixelSize
        let limit = min(maxPixelSize, max(width, height))
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: limit,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
