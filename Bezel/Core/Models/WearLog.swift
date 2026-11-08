import Foundation
import SwiftData

/// Daily wear is enough for V1; start/end times are optional.
@Model
final class WearLog {
    var id: UUID = UUID()
    /// Start of the calendar day worn.
    var date: Date = Date.now
    var startTime: Date?
    var endTime: Date?
    var notes: String = ""
    var watch: Watch?

    init(date: Date) {
        self.date = date
    }
}
