import Foundation
import UniformTypeIdentifiers

enum DocumentStorageError: LocalizedError {
    case unsupportedType(String)
    case unreadable(String)
    case copyFailed(String)
    case missing(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedType(let name): locf("“%@” isn't a PDF or an image. Only PDFs and common image formats can be stored.", name)
        case .unreadable(let name): locf("“%@” couldn't be read. It may have been moved, or the app may no longer have permission to open it.", name)
        case .copyFailed(let name): locf("“%@” couldn't be copied into your documents. Check that your disk has free space.", name)
        case .missing(let name): locf("The stored file for “%@” is missing. Use Replace File to attach it again.", name)
        }
    }
}

struct StoredFile: Sendable, Equatable {
    var fileName: String
    var originalName: String
    var byteCount: Int64
}

/// Where archived documents live. Files are copied into the app's own storage (the originals are
/// never moved or modified) and the database keeps only the stored file name.
protocol DocumentStorage: Sendable {
    /// Copies a PDF or image into storage. Throws for any other type or an unreadable file.
    func store(contentsOf url: URL) throws -> StoredFile
    func fileURL(for fileName: String) -> URL
    func fileExists(_ fileName: String) -> Bool
    func byteCount(of fileName: String) -> Int64?
    func delete(fileName: String) throws
}

struct FileDocumentStorage: DocumentStorage {
    let directory: URL

    static var defaultDirectory: URL {
        URL.applicationSupportDirectory.appending(path: "Chronocomparador/Documents", directoryHint: .isDirectory)
    }

    /// PDFs and images only.
    static func isSupported(_ type: UTType?) -> Bool {
        guard let type else { return false }
        return type.conforms(to: .pdf) || type.conforms(to: .image)
    }

    func fileURL(for fileName: String) -> URL {
        directory.appending(path: fileName, directoryHint: .notDirectory)
    }

    func fileExists(_ fileName: String) -> Bool {
        FileManager.default.fileExists(atPath: fileURL(for: fileName).path)
    }

    func byteCount(of fileName: String) -> Int64? {
        let size = (try? FileManager.default.attributesOfItem(atPath: fileURL(for: fileName).path))?[.size] as? NSNumber
        return size?.int64Value
    }

    func store(contentsOf url: URL) throws -> StoredFile {
        let name = url.lastPathComponent
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        guard FileManager.default.isReadableFile(atPath: url.path) else { throw DocumentStorageError.unreadable(name) }
        let type = (try? url.resourceValues(forKeys: [.contentTypeKey]))?.contentType
            ?? UTType(filenameExtension: url.pathExtension)
        guard Self.isSupported(type) else { throw DocumentStorageError.unsupportedType(name) }

        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            throw DocumentStorageError.copyFailed(name)
        }

        let ext = url.pathExtension.lowercased()
        let storedName = ext.isEmpty ? UUID().uuidString : "\(UUID().uuidString).\(ext)"
        do {
            try FileManager.default.copyItem(at: url, to: fileURL(for: storedName))
        } catch {
            throw DocumentStorageError.copyFailed(name)
        }
        return StoredFile(fileName: storedName, originalName: name, byteCount: byteCount(of: storedName) ?? 0)
    }

    func delete(fileName: String) throws {
        guard fileExists(fileName) else { return }
        try FileManager.default.removeItem(at: fileURL(for: fileName))
    }
}
