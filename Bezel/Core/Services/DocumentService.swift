import Foundation
import SwiftData

struct DocumentImportResult: Equatable {
    var importedCount = 0
    var failures: [String] = []

    var failureMessage: String? {
        failures.isEmpty ? nil : loc("These files couldn't be imported:\n") + failures.joined(separator: "\n")
    }
}

enum DocumentAvailability: Equatable {
    case available
    /// The record names a file that is no longer in storage.
    case missing
    /// The record has no file attached.
    case noFile
}

/// Importing, describing and removing archived documents. A failed file is reported by name and never
/// silently dropped; deleting a document removes its stored file too.
@MainActor
enum DocumentService {
    @discardableResult
    static func importFiles(
        _ urls: [URL],
        for watch: Watch,
        type: DocumentType?,
        date: Date = .now,
        name: String? = nil,
        notes: String = "",
        serviceRecord: ServiceRecord? = nil,
        storage: any DocumentStorage,
        context: ModelContext
    ) throws -> DocumentImportResult {
        var result = DocumentImportResult()
        for url in urls {
            do {
                let stored = try storage.store(contentsOf: url)
                let displayName = (urls.count == 1 ? name?.nilIfBlank : nil) ?? baseName(of: stored.originalName)
                let document = WatchDocument(name: displayName, type: type ?? guessType(fileName: stored.originalName), date: date)
                document.notes = notes
                document.storedFileName = stored.fileName
                document.originalFileName = stored.originalName
                context.insert(document)
                document.watch = watch
                document.serviceRecord = serviceRecord
                result.importedCount += 1
            } catch {
                result.failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
        if result.importedCount > 0 {
            watch.touch()
            try context.save()
        }
        return result
    }

    /// Edits metadata, optionally moving the document to another watch.
    static func update(
        _ document: WatchDocument,
        name: String,
        type: DocumentType,
        date: Date,
        notes: String,
        watch: Watch,
        in context: ModelContext
    ) throws {
        document.name = name.nilIfBlank ?? document.originalFileName ?? loc("Document")
        document.type = type
        document.date = date
        document.notes = notes
        if document.watch?.id != watch.id {
            document.watch = watch
            document.serviceRecord = nil          // a service record belongs to the old watch
        }
        try context.save()
    }

    /// Swaps the stored file (e.g. when it went missing). The old file is removed after the new one is safely stored.
    static func replaceFile(
        of document: WatchDocument,
        with url: URL,
        storage: any DocumentStorage,
        context: ModelContext
    ) throws {
        let stored = try storage.store(contentsOf: url)
        let old = document.storedFileName
        document.storedFileName = stored.fileName
        document.originalFileName = stored.originalName
        try context.save()
        if let old { try? storage.delete(fileName: old) }
    }

    static func delete(_ document: WatchDocument, storage: any DocumentStorage, context: ModelContext) throws {
        let fileName = document.storedFileName
        context.delete(document)
        try context.save()
        if let fileName { try? storage.delete(fileName: fileName) }
    }

    static func availability(of document: WatchDocument, storage: any DocumentStorage) -> DocumentAvailability {
        guard let fileName = document.storedFileName else { return .noFile }
        return storage.fileExists(fileName) ? .available : .missing
    }

    // MARK: Naming

    static func baseName(of fileName: String) -> String {
        let name = (fileName as NSString).deletingPathExtension
        return name.isEmpty ? fileName : name
    }

    /// A sensible default type from the file name, so most imports need no choosing. Always changeable.
    static func guessType(fileName: String) -> DocumentType {
        let name = fileName.lowercased()
        let ext = (name as NSString).pathExtension
        func has(_ words: [String]) -> Bool { words.contains { name.contains($0) } }

        if has(["warranty", "garantia", "garantía", "guarantee"]) { return .warrantyCard }
        if has(["certificate", "certificado", "cosc", "chronometer"]) { return .certificate }
        if has(["insurance", "valuation", "appraisal", "seguro", "tasaci"]) { return .insuranceValuation }
        if has(["ownership", "title", "provenance"]) { return .ownershipDocument }
        if has(["service"]) { return has(["report", "informe"]) ? .serviceReport : .serviceInvoice }
        if has(["report", "informe"]) { return .serviceReport }
        if has(["invoice", "receipt", "factura", "recibo", "purchase"]) { return .purchaseInvoice }
        if ["jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "gif", "webp"].contains(ext) { return .photograph }
        return .other
    }
}

extension DocumentType {
    var systemImage: String {
        switch self {
        case .purchaseInvoice: "receipt"
        case .warrantyCard: "checkmark.seal"
        case .serviceInvoice: "wrench.and.screwdriver"
        case .serviceReport: "doc.text.magnifyingglass"
        case .insuranceValuation: "shield"
        case .certificate: "rosette"
        case .ownershipDocument: "person.text.rectangle"
        case .photograph: "photo"
        case .other: "doc"
        }
    }
}
