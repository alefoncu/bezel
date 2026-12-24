import Foundation

enum DreamTargetStatus: Equatable {
    case noTarget
    case noValue
    /// The estimated value is at or below the target.
    case reached(margin: Decimal)
    /// Above the target by `amount`, which is `fraction` of the current value.
    case above(amount: Decimal, fraction: Double)
}

/// Read-only facts about a dream watch, from its target and valuation history.
extension Watch {
    var dreamTarget: Decimal? { dreamMetadata?.targetPrice }

    var dreamChangeSinceAdded: Decimal? {
        guard let added = dreamMetadata?.valueWhenAdded, let current = currentEstimatedValue else { return nil }
        return current - added
    }

    var dreamChangeFraction: Double? {
        guard let added = dreamMetadata?.valueWhenAdded, added > 0, let change = dreamChangeSinceAdded else { return nil }
        return NSDecimalNumber(decimal: change / added).doubleValue
    }

    var dreamTargetStatus: DreamTargetStatus {
        guard let target = dreamTarget else { return .noTarget }
        guard let current = currentEstimatedValue, current > 0 else { return .noValue }
        if current <= target { return .reached(margin: target - current) }
        let distance = current - target
        return .above(amount: distance, fraction: NSDecimalNumber(decimal: distance / current).doubleValue)
    }

    /// Distance used to sort "closest to target" first; watches without a target or value go last.
    var dreamDistanceSort: Double {
        switch dreamTargetStatus {
        case .reached: 0
        case .above(_, let fraction): fraction
        case .noTarget, .noValue: .infinity
        }
    }
}

extension DreamTargetStatus {
    func summary(currencyCode: String) -> String {
        let money = MoneyFormatter(currencyCode: currencyCode)
        switch self {
        case .noTarget: return loc("No target set")
        case .noValue: return loc("No estimated value yet")
        case .reached(let margin):
            return margin > 0 ? locf("Target reached: %@ below it", money.string(from: margin)) : loc("Target reached")
        case .above(let amount, let fraction):
            return locf("%@ above target (%@)", money.string(from: amount), fraction.formatted(.percent.precision(.fractionLength(1))))
        }
    }

    var isReached: Bool {
        if case .reached = self { return true }
        return false
    }
}
