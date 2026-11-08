import Foundation
import SwiftData

/// Metadata for an archived file. The file itself lives in managed storage (Phase 8),
/// referenced by `storedFileName`; it is never embedded in the database.
@Model
final class WatchDocument {
    var id: UUID = UUID()
    var name: String = ""
    var type: DocumentType = DocumentType.other
    var date: Date = Date.now
    var notes: String = ""
    var storedFileName: String?
    var originalFileName: String?
    var createdAt: Date = Date.now
    var watch: Watch?
    var serviceRecord: ServiceRecord?

    init(name: String, type: DocumentType, date: Date = .now) {
        self.name = name
        self.type = type
        self.date = date
    }
}
