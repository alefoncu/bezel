import Foundation

struct PriceAlert: Equatable {
    enum Kind: Equatable {
        case reachedTarget
        case materialChange
    }

    var kind: Kind
    var watchID: UUID
    var message: String
}

/// Decides when a new valuation deserves a notification, and sends it.
///
/// Honesty note: alerts are checked **when a new value is recorded**, whether typed in or (in future)
/// fetched from a market-data provider. With manual values nothing monitors the market by itself; the
/// UI says so. No provider is connected today, so there is no live monitoring to promise.
@MainActor
enum PriceAlertService {
    static let identifierPrefix = "price-alert-"

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: SettingsKey.priceAlertsEnabled) == nil
            || UserDefaults.standard.bool(forKey: SettingsKey.priceAlertsEnabled)
    }

    /// Alerts a change from `previous` to the watch's current value would raise, per its own settings.
    static func alerts(for watch: Watch, previous: Decimal?) -> [PriceAlert] {
        guard watch.ownershipStatus == .dream, let meta = watch.dreamMetadata,
              let previous, previous > 0, let current = watch.currentEstimatedValue, current > 0, current != previous
        else { return [] }

        let money = MoneyFormatter(currencyCode: watch.valuationCurrency)
        var result: [PriceAlert] = []

        if meta.alertWhenBelowTarget, let target = meta.targetPrice, previous > target, current <= target {
            result.append(PriceAlert(
                kind: .reachedTarget, watchID: watch.id,
                message: "\(watch.displayName) is now estimated at \(money.string(from: current)), at or below your target of \(money.string(from: target))."
            ))
        }

        let fraction = NSDecimalNumber(decimal: (current - previous) / previous).doubleValue
        if meta.alertOnMaterialChange, abs(fraction) >= meta.materialChangeThreshold {
            result.append(PriceAlert(
                kind: .materialChange, watchID: watch.id,
                message: "The estimated value of \(watch.displayName) changed by \(PercentageFormatter.signedString(fromFraction: fraction)) to \(money.string(from: current))."
            ))
        }
        return result
    }

    /// Evaluates and notifies. Never prompts for permission; see `ensureAuthorization`.
    @discardableResult
    static func evaluate(
        _ watch: Watch,
        previous: Decimal?,
        scheduler: any NotificationScheduling,
        enabled: Bool = isEnabled,
        now: Date = .now
    ) async -> [PriceAlert] {
        guard enabled else { return [] }
        let alerts = alerts(for: watch, previous: previous)
        guard !alerts.isEmpty, await scheduler.authorizationState() == .authorized else { return alerts }
        for alert in alerts {
            let kind = alert.kind == .reachedTarget ? "target" : "change"
            try? await scheduler.schedule(ReminderNotification(
                id: "\(identifierPrefix)\(watch.id.uuidString)-\(kind)",
                title: loc("Price alert"),
                body: alert.message,
                fireDate: now.addingTimeInterval(2)
            ))
        }
        return alerts
    }

    /// Asks for notification permission, once, when the user turns alerts on.
    static func ensureAuthorization(_ scheduler: any NotificationScheduling) async {
        if await scheduler.authorizationState() == .notDetermined { _ = try? await scheduler.requestAuthorization() }
    }
}
