import Foundation
import SwiftData

/// The photo and document files that travel inside a backup, keyed by their stored file name.
struct BackupFiles: Codable, Equatable {
    var photos: [String: Data] = [:]
    var documents: [String: Data] = [:]

    var count: Int { photos.count + documents.count }
}

extension CollectionBackup {
    var photoNames: Set<String> {
        Set(watches.flatMap { [$0.primaryImageFileName].compactMap { $0 } + $0.photos.map(\.fileName) })
    }

    var documentNames: Set<String> {
        Set(watches.flatMap { $0.documents.compactMap(\.storedFileName) })
    }

    /// Files the collection points to that couldn't be put in the backup.
    var missingFileCount: Int { photoNames.count + documentNames.count - (files?.count ?? 0) }

    mutating func attachFiles(imageStorage: any ImageStorage, documentStorage: any DocumentStorage) {
        var attached = BackupFiles()
        for name in photoNames { attached.photos[name] = try? Data(contentsOf: imageStorage.fileURL(for: name)) }
        for name in documentNames { attached.documents[name] = try? Data(contentsOf: documentStorage.fileURL(for: name)) }
        files = attached
    }
}

extension CollectionRestore {
    /// Writes every backed-up file that the collection points to and that isn't on disk. Never overwrites.
    /// Returns how many were written and how many of the backup's watches' files are still missing.
    static func restoreFiles(of backup: CollectionBackup, in context: ModelContext,
                             imageStorage: any ImageStorage, documentStorage: any DocumentStorage) throws -> (written: Int, missing: Int) {
        let ids = Set(backup.watches.map(\.id))
        let watches = try context.fetch(FetchDescriptor<Watch>()).filter { ids.contains($0.id) }
        var written = 0, missing = 0

        func restore(_ name: String, from data: Data?, to url: URL) {
            guard !FileManager.default.fileExists(atPath: url.path) else { return }
            // A backup is a file from outside: a name must never lead out of the app's folder.
            guard isSafeFileName(name), let data else { missing += 1; return }
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: url, options: .atomic)
                written += 1
            } catch {
                missing += 1
            }
        }

        let photos = Set(watches.flatMap { [$0.primaryImageFileName].compactMap { $0 } + ($0.photos ?? []).map(\.fileName) })
        for name in photos { restore(name, from: backup.files?.photos[name], to: imageStorage.fileURL(for: name)) }
        let documents = Set(watches.flatMap { $0.allDocuments.compactMap(\.storedFileName) })
        for name in documents { restore(name, from: backup.files?.documents[name], to: documentStorage.fileURL(for: name)) }
        return (written, missing)
    }

    static func isSafeFileName(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && !name.contains("/")
    }
}
