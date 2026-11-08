import Foundation

/// Flat, sortable snapshot of a document for tables.
struct DocumentRow: Identifiable, Hashable {
    let id: UUID
    let document: WatchDocument
    let name: String
    let typeTitle: String
    let watchName: String
    let date: Date
    let size: Int64
    let availability: DocumentAvailability

    @MainActor
    init(_ document: WatchDocument, storage: any DocumentStorage) {
        self.document = document
        id = document.id
        name = document.name
        typeTitle = document.type.title
        watchName = document.watch?.displayName ?? "—"
        date = document.date
        availability = DocumentService.availability(of: document, storage: storage)
        size = document.storedFileName.flatMap { storage.byteCount(of: $0) } ?? 0
    }

    static func == (lhs: DocumentRow, rhs: DocumentRow) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
