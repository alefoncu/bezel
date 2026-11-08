import Foundation

struct PortfolioSummary: Equatable {
    var currency: String
    var watchCount: Int
    /// Sum of purchase prices (in `currency`) of owned watches that have one.
    var investedCapital: Decimal
    /// Sum of estimated values (in `currency`) of owned watches that have one.
    var currentValue: Decimal
    /// Gain over only those watches that have both a purchase price and a value, so the comparison is like for like.
    var gainLoss: Decimal
    var gainFraction: Double?
    /// Owned watches with no estimated value yet.
    var unvaluedCount: Int
    /// Watches with amounts in another currency. They are excluded until conversion exists.
    var otherCurrencyCount: Int
}

enum PortfolioCalculator {
    static func summary(for watches: [Watch], currency: String) -> PortfolioSummary {
        let owned = watches.filter { $0.ownershipStatus == .owned }
        var invested: Decimal = 0
        var current: Decimal = 0
        var comparableCost: Decimal = 0
        var comparableGain: Decimal = 0
        var unvalued = 0
        var other = 0

        for watch in owned {
            let priceMatches = watch.purchasePrice != nil && watch.purchaseCurrency == currency
            let valueMatches = watch.currentEstimatedValue != nil && watch.valuationCurrency == currency
            let priceForeign = watch.purchasePrice != nil && watch.purchaseCurrency != currency
            let valueForeign = watch.currentEstimatedValue != nil && watch.valuationCurrency != currency
            if priceForeign || valueForeign { other += 1 }
            if watch.currentEstimatedValue == nil { unvalued += 1 }

            if priceMatches, let price = watch.purchasePrice { invested += price }
            if valueMatches, let value = watch.currentEstimatedValue { current += value }
            if priceMatches, valueMatches, let price = watch.purchasePrice, let value = watch.currentEstimatedValue {
                comparableCost += price
                comparableGain += value - price
            }
        }

        let fraction: Double? = comparableCost > 0
            ? NSDecimalNumber(decimal: comparableGain / comparableCost).doubleValue
            : nil

        return PortfolioSummary(
            currency: currency,
            watchCount: owned.count,
            investedCapital: invested,
            currentValue: current,
            gainLoss: comparableGain,
            gainFraction: fraction,
            unvaluedCount: unvalued,
            otherCurrencyCount: other
        )
    }
}
