import AppKit
import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct DocumentTests {
    // MARK: Helpers

    private func tempDirectory() -> URL {
        URL.temporaryDirectory.appending(path: "chrono-docs-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    private func write(_ data: Data, named name: String, in directory: URL) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: name)
        try data.write(to: url)
        return url
    }

    private func pdf(named name: String = "invoice.pdf", in directory: URL) throws -> URL {
        try write(Data("%PDF-1.4\n1 0 obj\n<<>>\nendobj\ntrailer\n<<>>\n%%EOF".utf8), named: name, in: directory)
    }

    private func png(named name: String = "card.png", in directory: URL) throws -> URL {
        let rep = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 40, pixelsHigh: 30, bitsPerSample: 8,
                                                samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        return try write(try #require(rep.representation(using: .png, properties: [:])), named: name, in: directory)
    }

    private func makeWatch(_ context: ModelContext, name: String = "Submariner") throws -> Watch {
        var draft = WatchDraft(currency: "EUR")
        draft.brand = "Rolex"; draft.model = name
        return try WatchEditor.create(from: draft, in: context)
    }

    // MARK: Storage

    @Test func storageCopiesPDFsAndImagesAndLeavesOriginals() throws {
        let source = tempDirectory(), store = tempDirectory()
        defer { try? FileManager.default.removeItem(at: source); try? FileManager.default.removeItem(at: store) }
        let storage = FileDocumentStorage(directory: store)

        let pdfURL = try pdf(in: source)
        let stored = try storage.store(contentsOf: pdfURL)
        #expect(stored.originalName == "invoice.pdf")
        #expect(stored.fileName.hasSuffix(".pdf") && stored.fileName != "invoice.pdf")
        #expect(storage.fileExists(stored.fileName))
        #expect(stored.byteCount == storage.byteCount(of: stored.fileName))
        #expect(stored.byteCount > 0)
        #expect(FileManager.default.fileExists(atPath: pdfURL.path))              // the original is untouched

        let image = try storage.store(contentsOf: png(in: source))
        #expect(image.fileName.hasSuffix(".png"))
        #expect(image.fileName != stored.fileName)

        // Two imports of the same file are independent copies.
        let again = try storage.store(contentsOf: pdfURL)
        #expect(again.fileName != stored.fileName)

        try storage.delete(fileName: stored.fileName)
        #expect(!storage.fileExists(stored.fileName))
        try storage.delete(fileName: stored.fileName)                             // deleting twice is harmless
    }

    @Test func storageRejectsOtherTypesAndMissingFiles() throws {
        let source = tempDirectory(), store = tempDirectory()
        defer { try? FileManager.default.removeItem(at: source); try? FileManager.default.removeItem(at: store) }
        let storage = FileDocumentStorage(directory: store)

        let text = try write(Data("hello".utf8), named: "notes.txt", in: source)
        #expect(throws: DocumentStorageError.self) { try storage.store(contentsOf: text) }
        let word = try write(Data("x".utf8), named: "scan.docx", in: source)
        #expect(throws: DocumentStorageError.self) { try storage.store(contentsOf: word) }
        #expect(throws: DocumentStorageError.self) { try storage.store(contentsOf: source.appending(path: "gone.pdf")) }
        #expect(!FileManager.default.fileExists(atPath: store.path) || ((try? FileManager.default.contentsOfDirectory(atPath: store.path))?.isEmpty ?? true))

        #expect(DocumentStorageError.unsupportedType("a.txt").localizedDescription.contains("PDF"))
        #expect(storage.byteCount(of: "nothing.pdf") == nil)
    }

    // MARK: Service

    @Test func importCreatesRecordsWithGuessedTypeNamesAndWatch() throws {
        let source = tempDirectory(), store = tempDirectory()
        defer { try? FileManager.default.removeItem(at: source); try? FileManager.default.removeItem(at: store) }
        let storage = FileDocumentStorage(directory: store)
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)

        let urls = [try pdf(named: "Purchase Invoice 2024.pdf", in: source), try png(named: "warranty-card.png", in: source)]
        let result = try DocumentService.importFiles(urls, for: watch, type: nil, storage: storage, context: context)
        #expect(result.importedCount == 2 && result.failures.isEmpty)

        let documents = watch.allDocuments.sorted { $0.name < $1.name }
        #expect(documents.map(\.name) == ["Purchase Invoice 2024", "warranty-card"])       // multiple files keep their own names
        #expect(documents.map(\.type) == [.purchaseInvoice, .warrantyCard])
        #expect(documents.allSatisfy { $0.storedFileName != nil && $0.originalFileName != nil })
        #expect(documents.allSatisfy { DocumentService.availability(of: $0, storage: storage) == .available })

        // A single file can be given its own name and type.
        let one = try DocumentService.importFiles([try pdf(named: "x.pdf", in: source)], for: watch, type: .certificate,
                                                  name: " COSC certificate ", notes: "Original", storage: storage, context: context)
        #expect(one.importedCount == 1)
        let named = try #require(watch.allDocuments.first { $0.name == "COSC certificate" })
        #expect(named.type == .certificate && named.notes == "Original")
    }

    @Test func badFilesAreReportedByNameWhileGoodOnesImport() throws {
        let source = tempDirectory(), store = tempDirectory()
        defer { try? FileManager.default.removeItem(at: source); try? FileManager.default.removeItem(at: store) }
        let storage = FileDocumentStorage(directory: store)
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)

        let result = try DocumentService.importFiles(
            [try pdf(in: source), try write(Data("x".utf8), named: "budget.xlsx", in: source), source.appending(path: "missing.pdf")],
            for: watch, type: .other, storage: storage, context: context)
        #expect(result.importedCount == 1)
        #expect(result.failures.count == 2)
        let message = try #require(result.failureMessage)
        #expect(message.contains("budget.xlsx") && message.contains("missing.pdf"))
        #expect(watch.allDocuments.count == 1)

        let none = try DocumentService.importFiles([source.appending(path: "nope.pdf")], for: watch, type: nil, storage: storage, context: context)
        #expect(none.importedCount == 0 && watch.allDocuments.count == 1)
    }

    @Test func deleteRemovesRecordAndFile() throws {
        let source = tempDirectory(), store = tempDirectory()
        defer { try? FileManager.default.removeItem(at: source); try? FileManager.default.removeItem(at: store) }
        let storage = FileDocumentStorage(directory: store)
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        try DocumentService.importFiles([try pdf(in: source)], for: watch, type: .other, storage: storage, context: context)
        let document = try #require(watch.allDocuments.first)
        let file = try #require(document.storedFileName)

        try DocumentService.delete(document, storage: storage, context: context)
        #expect(watch.allDocuments.isEmpty)
        #expect(!storage.fileExists(file))
        #expect(FileManager.default.fileExists(atPath: source.appending(path: "invoice.pdf").path))   // original kept
    }

    @Test func missingFilesAreDetectedAndCanBeReplaced() throws {
        let source = tempDirectory(), store = tempDirectory()
        defer { try? FileManager.default.removeItem(at: source); try? FileManager.default.removeItem(at: store) }
        let storage = FileDocumentStorage(directory: store)
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        try DocumentService.importFiles([try pdf(in: source)], for: watch, type: .other, storage: storage, context: context)
        let document = try #require(watch.allDocuments.first)
        let oldFile = try #require(document.storedFileName)

        try FileManager.default.removeItem(at: storage.fileURL(for: oldFile))                  // file vanishes behind the app's back
        #expect(DocumentService.availability(of: document, storage: storage) == .missing)

        try DocumentService.replaceFile(of: document, with: try png(named: "scan.png", in: source), storage: storage, context: context)
        #expect(DocumentService.availability(of: document, storage: storage) == .available)
        #expect(document.originalFileName == "scan.png" && document.storedFileName != oldFile)

        let bare = WatchDocument(name: "Paper", type: .other)
        context.insert(bare)
        #expect(DocumentService.availability(of: bare, storage: storage) == .noFile)

        // A failed replacement leaves the existing file in place.
        let current = try #require(document.storedFileName)
        #expect(throws: DocumentStorageError.self) {
            try DocumentService.replaceFile(of: document, with: try self.write(Data("x".utf8), named: "no.txt", in: source),
                                            storage: storage, context: context)
        }
        #expect(document.storedFileName == current && storage.fileExists(current))
    }

    @Test func updatingMovesADocumentBetweenWatchesAndDropsItsServiceLink() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let first = try makeWatch(context, name: "A")
        let second = try makeWatch(context, name: "B")
        let record = ServiceRecord(date: .now, serviceType: .inspection); context.insert(record); record.watch = first
        let document = WatchDocument(name: "Old", type: .other); context.insert(document)
        document.watch = first; document.serviceRecord = record

        try DocumentService.update(document, name: "  ", type: .serviceReport, date: .now, notes: "n", watch: second, in: context)
        #expect(document.watch?.id == second.id && document.serviceRecord == nil)
        #expect(document.type == .serviceReport && document.name == "Document")                // blank name falls back
        #expect(first.allDocuments.isEmpty && second.allDocuments.count == 1)
    }

    @Test func serviceRecordAttachmentsSurviveRecordDeletion() throws {
        let source = tempDirectory(), store = tempDirectory()
        defer { try? FileManager.default.removeItem(at: source); try? FileManager.default.removeItem(at: store) }
        let storage = FileDocumentStorage(directory: store)
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        var draft = ServiceRecordDraft(currency: "EUR"); draft.serviceType = .fullService
        let record = try ServiceRecordEditor.save(draft, for: watch, in: context)

        try DocumentService.importFiles([try pdf(named: "service invoice.pdf", in: source)], for: watch, type: .serviceInvoice,
                                        serviceRecord: record, storage: storage, context: context)
        #expect(record.documents?.count == 1 && watch.allDocuments.first?.serviceRecord === record)

        try ServiceRecordEditor.delete(record, in: context)
        #expect(watch.allDocuments.count == 1 && watch.allDocuments.first?.serviceRecord == nil)  // the document stays with the watch
    }

    @Test func deletingAWatchRemovesItsDocumentAndPhotoFiles() throws {
        let source = tempDirectory(), docStore = tempDirectory(), imgStore = tempDirectory()
        defer { [source, docStore, imgStore].forEach { try? FileManager.default.removeItem(at: $0) } }
        let documents = FileDocumentStorage(directory: docStore)
        let images = FileImageStorage(directory: imgStore)
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let keeper = try makeWatch(context, name: "Keeper")

        try DocumentService.importFiles([try pdf(in: source)], for: watch, type: .other, storage: documents, context: context)
        try DocumentService.importFiles([try pdf(named: "keep.pdf", in: source)], for: keeper, type: .other, storage: documents, context: context)
        _ = try WatchPhotoService.importPhotos([try png(in: source), try png(named: "b.png", in: source)], for: watch,
                                               makeFirstPrimary: true, storage: images, context: context)
        let docFile = try #require(watch.allDocuments.first?.storedFileName)
        let keptFile = try #require(keeper.allDocuments.first?.storedFileName)
        let primary = try #require(watch.primaryImageFileName)
        let extra = try #require(watch.photos?.first?.fileName)

        try WatchEditor.delete([watch], in: context, imageStorage: images, documentStorage: documents)
        #expect(!documents.fileExists(docFile))
        #expect(documents.fileExists(keptFile))                                                 // other watches' files are untouched
        #expect(images.thumbnail(fileName: primary, maxPixelSize: 50) == nil)
        #expect(images.thumbnail(fileName: extra, maxPixelSize: 50) == nil)
        #expect(try context.fetchCount(FetchDescriptor<WatchDocument>()) == 1)
    }

    // MARK: Naming and routing

    @Test func typeGuessingFromFileNames() {
        let cases: [(String, DocumentType)] = [
            ("Rolex-Warranty-Card.pdf", .warrantyCard), ("garantía.jpg", .warrantyCard), ("COSC certificate.pdf", .certificate),
            ("insurance valuation 2025.pdf", .insuranceValuation), ("Service Invoice March.pdf", .serviceInvoice),
            ("Service report.pdf", .serviceReport), ("receipt.pdf", .purchaseInvoice), ("Factura compra.pdf", .purchaseInvoice),
            ("IMG_1234.HEIC", .photograph), ("scan.pdf", .other), ("ownership-proof.pdf", .ownershipDocument),
        ]
        for (name, expected) in cases {
            #expect(DocumentService.guessType(fileName: name) == expected, "\(name)")
        }
        #expect(DocumentService.baseName(of: "invoice.final.pdf") == "invoice.final")
        #expect(DocumentService.baseName(of: ".hidden") == ".hidden")
        #expect(Set(DocumentType.allCases.map(\.systemImage)).count == DocumentType.allCases.count)
    }

    @Test func importActionGoesToDocumentsAndRequestsThePicker() {
        let router = AppRouter(section: .overview)
        #expect(router.canPerform(.importDocument))
        router.perform(.importDocument)
        #expect(router.section == .documents && router.isImportingDocuments)
    }

    @Test func rowsReportMissingFilesAndSizes() throws {
        let source = tempDirectory(), store = tempDirectory()
        defer { try? FileManager.default.removeItem(at: source); try? FileManager.default.removeItem(at: store) }
        let storage = FileDocumentStorage(directory: store)
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        try DocumentService.importFiles([try pdf(in: source)], for: watch, type: .other, storage: storage, context: context)
        let document = try #require(watch.allDocuments.first)

        let ok = DocumentRow(document, storage: storage)
        #expect(ok.availability == .available && ok.size > 0 && ok.watchName == "Rolex Submariner")
        try storage.delete(fileName: try #require(document.storedFileName))
        let gone = DocumentRow(document, storage: storage)
        #expect(gone.availability == .missing && gone.size == 0)
    }

    @Test func globalSearchStillFindsDocumentsByNameAndNotes() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let document = WatchDocument(name: "Rolex warranty card", type: .warrantyCard)
        document.notes = "Bought at the boutique"
        context.insert(document); document.watch = watch
        #expect(GlobalSearch.results(in: [watch], query: "warranty").documents.count == 1)
        #expect(GlobalSearch.results(in: [watch], query: "boutique").documents.count == 1)
    }
}
