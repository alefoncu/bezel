import Foundation
import SwiftData

/// A dated collector note. `Watch.notes` remains the single free-form summary note.
@Model
final class WatchNote {
    var id: UUID = UUID()
    var body: String = ""
    var createdAt: Date = Date.now
    var watch: Watch?

    init(body: String, createdAt: Date = .now) {
        self.body = body
        self.createdAt = createdAt
    }
}
