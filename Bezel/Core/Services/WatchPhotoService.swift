import Foundation
import SwiftData

struct PhotoImportResult: Equatable {
    var imported = 0
    /// File names that could not be imported, with the reason.
    var failures: [String] = []

    var failureMessage: String? {
        guard !failures.isEmpty else { return nil }
        return loc("These files couldn't be imported:\n") + failures.joined(separator: "\n")
    }
}

/// Primary photo and additional photos for a watch. Files that fail to import are reported,
/// never silently dropped; files no longer referenced are deleted.
@MainActor
enum WatchPhotoService {
    static func importPhotos(
        _ urls: [URL],
        for watch: Watch,
        makeFirstPrimary: Bool,
        storage: any ImageStorage,
        context: ModelContext
    ) throws -> PhotoImportResult {
        var result = PhotoImportResult()
        var replacedPrimary: String?
        var nextOrder = (watch.photos ?? []).map(\.sortOrder).max().map { $0 + 1 } ?? 0
        var primaryAvailable = makeFirstPrimary || watch.primaryImageFileName == nil

        for url in urls {
            do {
                let fileName = try storage.store(imageData: try readData(at: url))
                if primaryAvailable {
                    replacedPrimary = replacedPrimary ?? watch.primaryImageFileName
                    watch.primaryImageFileName = fileName
                    primaryAvailable = false
                } else {
                    let photo = WatchPhoto(fileName: fileName, sortOrder: nextOrder)
                    context.insert(photo)
                    photo.watch = watch
                    nextOrder += 1
                }
                result.imported += 1
            } catch {
                result.failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
            }
        }

        watch.touch()
        try context.save()
        if let replacedPrimary { storage.delete(fileName: replacedPrimary) }
        return result
    }

    /// Promotes an additional photo to primary; the previous primary becomes an additional photo.
    static func makePrimary(_ photo: WatchPhoto, for watch: Watch, context: ModelContext) throws {
        let previous = watch.primaryImageFileName
        watch.primaryImageFileName = photo.fileName
        if let previous {
            photo.fileName = previous
        } else {
            context.delete(photo)
        }
        watch.touch()
        try context.save()
    }

    static func remove(_ photo: WatchPhoto, storage: any ImageStorage, context: ModelContext) throws {
        let fileName = photo.fileName
        photo.watch?.touch()
        context.delete(photo)
        try context.save()
        storage.delete(fileName: fileName)
    }

    static func removePrimary(for watch: Watch, storage: any ImageStorage, context: ModelContext) throws {
        guard let fileName = watch.primaryImageFileName else { return }
        watch.primaryImageFileName = nil
        watch.touch()
        try context.save()
        storage.delete(fileName: fileName)
    }

    private static func readData(at url: URL) throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return try Data(contentsOf: url)
    }
}
