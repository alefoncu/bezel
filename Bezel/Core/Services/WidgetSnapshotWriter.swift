import Foundation
import WidgetKit

/// Keeps the widgets' snapshot current. Called when the collection changes.
@MainActor
enum WidgetSnapshotWriter {
    static func snapshot(for watches: [Watch], hideValues: Bool, currency: String, now: Date = .now) -> WidgetSnapshot {
        let owned = watches.filter { $0.ownershipStatus == .owned }
        let summary = PortfolioCalculator.summary(for: watches, currency: currency)
        let valueText: String? = (hideValues || summary.currentValue == 0) ? nil
            : MoneyFormatter(currencyCode: summary.currency).string(from: summary.currentValue)

        var generator = SystemRandomNumberGenerator()
        let suggestion = SurprisePicker.pick(from: owned, now: now, using: &generator)?.displayName

        let upcoming = owned
            .flatMap { watch in watch.allServiceTasks.filter { !$0.isCompleted && $0.dueDate != nil }.map { (watch, $0) } }
            .min { ($0.1.dueDate ?? .distantFuture) < ($1.1.dueDate ?? .distantFuture) }

        return WidgetSnapshot(
            updatedAt: now,
            watchCount: owned.count,
            valueText: valueText,
            valuesHidden: hideValues,
            wornTodayName: owned.first(where: { WearService.isWorn($0, on: now) })?.displayName,
            suggestionName: suggestion,
            nextReminderTitle: upcoming?.1.title,
            nextReminderWatch: upcoming?.0.displayName,
            nextReminderDate: upcoming?.1.dueDate
        )
    }

    static func update(_ watches: [Watch]) {
        let hide = UserDefaults.standard.bool(forKey: SettingsKey.hideValues)
        let current = snapshot(for: watches, hideValues: hide, currency: CurrencyPreference.stored)
        // Don't rewrite (and reload every widget) when only the timestamp or the random suggestion changed.
        if let old = WidgetSnapshot.read(),
           old.watchCount == current.watchCount, old.valueText == current.valueText, old.valuesHidden == current.valuesHidden,
           old.wornTodayName == current.wornTodayName, old.nextReminderTitle == current.nextReminderTitle,
           old.nextReminderDate == current.nextReminderDate, old.nextReminderWatch == current.nextReminderWatch {
            return
        }
        try? current.write()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
