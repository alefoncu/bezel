import Foundation

/// A small, privacy-aware summary the app writes for its widgets. Widgets can't open the app's database,
/// so they read this file from the shared App Group container instead. Values are left out when Hide Values is on.
struct WidgetSnapshot: Codable, Equatable {
    static let groupID = "group.com.chronocomparador.app"

    var updatedAt: Date
    var watchCount: Int
    /// `nil` when values are hidden or there is nothing valued yet.
    var valueText: String?
    var valuesHidden: Bool
    var wornTodayName: String?
    var suggestionName: String?
    var nextReminderTitle: String?
    var nextReminderWatch: String?
    var nextReminderDate: Date?

    static let placeholder = WidgetSnapshot(
        updatedAt: .now, watchCount: 6, valueText: "€48,200", valuesHidden: false, wornTodayName: "Submariner",
        suggestionName: "Speedmaster", nextReminderTitle: "Full service", nextReminderWatch: "Speedmaster",
        nextReminderDate: Calendar.current.date(byAdding: .day, value: 12, to: .now)
    )

    static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)?
            .appending(path: "widget-snapshot.json")
    }

    static func read() -> WidgetSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    func write() throws {
        guard let url = Self.fileURL else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(self).write(to: url, options: .atomic)
    }
}
