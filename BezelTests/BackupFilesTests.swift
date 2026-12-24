import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct BackupFilesTests {
    private func folders() -> (FileImageStorage, FileDocumentStorage, URL) {
        let root = URL.temporaryDirectory.appending(path: "chrono-backup-\(UUID().uuidString)", directoryHint: .isDirectory)
        return (FileImageStorage(directory: root.appending(path: "Images")),
                FileDocumentStorage(directory: root.appending(path: "Documents")), root)
    }

    private func backup(photo: String, documents: any DocumentStorage, images: any ImageStorage) throws -> CollectionBackup {
        let container = try PersistenceController.makeInMemoryContainer()
        let watch = Watch(brand: "B", model: "M")
        container.mainContext.insert(watch)
        watch.primaryImageFileName = photo
        let document = WatchDocument(name: "Invoice", type: .purchaseInvoice, date: .now)
        container.mainContext.insert(document)
        document.storedFileName = "invoice.pdf"
        document.watch = watch
        try container.mainContext.save()
        var backup = CollectionBackup.make(from: [watch])
        backup.attachFiles(imageStorage: images, documentStorage: documents)
        return try CollectionRestore.load(try backup.encoded())
    }

    @Test func photosAndDocumentsTravelInsideTheBackup() throws {
        let (images, documents, root) = folders()
        let (newImages, newDocuments, newRoot) = folders()
        defer { [root, newRoot].forEach { try? FileManager.default.removeItem(at: $0) } }
        for (url, text) in [(images.fileURL(for: "photo.jpg"), "photo"), (documents.fileURL(for: "invoice.pdf"), "pdf")] {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url)
        }
        let loaded = try backup(photo: "photo.jpg", documents: documents, images: images)
        #expect(loaded.files?.count == 2 && loaded.missingFileCount == 0)

        let target = try PersistenceController.makeInMemoryContainer()
        try CollectionRestore.restore(loaded, into: target.mainContext)
        let first = try CollectionRestore.restoreFiles(of: loaded, in: target.mainContext, imageStorage: newImages, documentStorage: newDocuments)
        #expect(first.written == 2 && first.missing == 0)
        #expect(try Data(contentsOf: newDocuments.fileURL(for: "invoice.pdf")) == Data("pdf".utf8))

        // A second restore overwrites nothing.
        try Data("edited".utf8).write(to: newDocuments.fileURL(for: "invoice.pdf"))
        let second = try CollectionRestore.restoreFiles(of: loaded, in: target.mainContext, imageStorage: newImages, documentStorage: newDocuments)
        #expect(second.written == 0)
        #expect(try Data(contentsOf: newDocuments.fileURL(for: "invoice.pdf")) == Data("edited".utf8))
    }

    @Test func fileNamesFromABackupCannotLeaveTheAppFolder() throws {
        let (images, documents, root) = folders()
        defer { try? FileManager.default.removeItem(at: root) }
        var hostile = try backup(photo: "../escaped.jpg", documents: documents, images: images)
        hostile.files = BackupFiles(photos: ["../escaped.jpg": Data("x".utf8)])
        let target = try PersistenceController.makeInMemoryContainer()
        try CollectionRestore.restore(hostile, into: target.mainContext)
        let result = try CollectionRestore.restoreFiles(of: hostile, in: target.mainContext, imageStorage: images, documentStorage: documents)
        #expect(result.written == 0 && result.missing == 2)
        #expect(!FileManager.default.fileExists(atPath: root.appending(path: "escaped.jpg").path))
    }
}
