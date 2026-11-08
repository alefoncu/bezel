import Foundation
import SwiftData

/// A user-configurable reminder. Intervals are the user's choice, not manufacturer truth.
@Model
final class ServiceTask {
    var id: UUID = UUID()
    var kind: ServiceTaskKind = ServiceTaskKind.custom
    var title: String = ""
    var dueDate: Date?
    /// If set, completing the task schedules the next one this many months later.
    var repeatIntervalMonths: Int?
    var isCompleted: Bool = false
    var completedAt: Date?
    /// Identifier of the pending UserNotifications request, if one is scheduled.
    var notificationIdentifier: String?
    var notes: String = ""
    var watch: Watch?

    init(kind: ServiceTaskKind, title: String, dueDate: Date?) {
        self.kind = kind
        self.title = title
        self.dueDate = dueDate
    }
}
