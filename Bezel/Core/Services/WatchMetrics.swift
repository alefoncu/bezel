import Foundation

/// Derived, read-only facts about a watch. Nothing here is persisted.
extension Watch {
    /// Gain or loss versus purchase price. `nil` unless both amounts exist in the same currency.
    var gainLoss: Decimal? {
        guard let purchasePrice, let currentEstimatedValue, purchaseCurrency == valuationCurrency else { return nil }
        return currentEstimatedValue - purchasePrice
    }

    var gainFraction: Double? {
        guard let purchasePrice, purchasePrice > 0, let gainLoss else { return nil }
        return NSDecimalNumber(decimal: gainLoss / purchasePrice).doubleValue
    }

    /// Rate of the most recent session that has one, in seconds per day.
    var latestTimingRate: Double? {
        allTimingSessions
            .filter { $0.status != .cancelled && $0.calculatedRateSecondsPerDay != nil }
            .max { $0.startDate < $1.startDate }?
            .calculatedRateSecondsPerDay
    }

    var lastServiceDate: Date? { allServiceRecords.map(\.date).max() }
    var lastWornDate: Date? { allWearLogs.map(\.date).max() }

    /// The open reminder due soonest.
    var nextDueTask: ServiceTask? {
        allServiceTasks
            .filter { !$0.isCompleted && $0.dueDate != nil }
            .min { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }
}
