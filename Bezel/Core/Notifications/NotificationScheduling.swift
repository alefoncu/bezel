import Foundation
import UserNotifications

enum NotificationAuthorization: Sendable, Equatable {
    case notDetermined, authorized, denied
}

struct ReminderNotification: Sendable, Equatable {
    var id: String
    var title: String
    var body: String
    var fireDate: Date
}

/// Local notifications behind a protocol, so reminder logic is testable and the system API is
/// touched in one place. Nothing here talks to a server.
protocol NotificationScheduling: Sendable {
    func authorizationState() async -> NotificationAuthorization
    /// Shows the system permission prompt if it hasn't been answered yet. Returns whether notifications are allowed.
    func requestAuthorization() async throws -> Bool
    func schedule(_ notification: ReminderNotification) async throws
    func cancel(identifiers: [String]) async
    func pendingIdentifiers() async -> Set<String>
}

struct UserNotificationScheduler: NotificationScheduling {
    func authorizationState() async -> NotificationAuthorization {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        default: return .authorized
        }
    }

    func requestAuthorization() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    func schedule(_ notification: ReminderNotification) async throws {
        let content = UNMutableNotificationContent()
        content.title = notification.title
        content.body = notification.body
        content.sound = .default

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: notification.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: notification.id, content: content, trigger: trigger)
        try await UNUserNotificationCenter.current().add(request)
    }

    func cancel(identifiers: [String]) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func pendingIdentifiers() async -> Set<String> {
        Set(await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier))
    }
}

/// For previews: schedules nothing.
struct NoopNotificationScheduler: NotificationScheduling {
    func authorizationState() async -> NotificationAuthorization { .denied }
    func requestAuthorization() async throws -> Bool { false }
    func schedule(_ notification: ReminderNotification) async throws {}
    func cancel(identifiers: [String]) async {}
    func pendingIdentifiers() async -> Set<String> { [] }
}
