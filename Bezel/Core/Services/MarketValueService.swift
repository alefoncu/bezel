import Foundation
import SwiftData

enum ValuationError: LocalizedError {
    case invalidValue
    case futureDate
    case cannotDeletePurchase

    var errorDescription: String? {
        switch self {
        case .invalidValue: loc("Enter a value greater than zero.")
        case .futureDate: loc("A valuation can't be dated in the future.")
        case .cannotDeletePurchase: loc("The purchase price isn't a valuation. Edit the watch to change it.")
        }
    }
}

enum QuoteOutcome: Equatable {
    /// The quote became the watch's current estimated value.
    case updated
    /// The quote was stored in history, but a manual estimate stays the current value.
    case keptManualValue
    /// The quote was stored in history but is in another currency, so it isn't the current value.
    case currencyMismatch
    /// An identical point already existed; nothing changed.
    case duplicate
}

/// Records and interprets valuations for a watch.
///
/// Policy (never overwrite silently):
/// - Every valuation is appended as a `PricePoint`; history is never rewritten.
/// - `Watch.currentEstimatedValue` is a cache of the *current estimate*: the latest **manual**
///   estimate if the user has entered any, otherwise the latest automatic one. An automatic
///   quote therefore never replaces a value the user entered; it is kept in history only.
/// - The purchase price is a fact, not an estimate, and is never the current estimated value.
@MainActor
enum MarketValueService {
    static let staleAfterDays = 180

    // MARK: Recording

    @discardableResult
    static func recordManual(
        value: Decimal,
        date: Date,
        note: String = "",
        for watch: Watch,
        in context: ModelContext,
        now: Date = .now
    ) throws -> PricePoint {
        guard value > 0 else { throw ValuationError.invalidValue }
        guard date <= now else { throw ValuationError.futureDate }

        let point = PricePoint(
            date: date, value: value, currency: watch.valuationCurrency, source: .manual,
            sourceDescription: note.nilIfBlank ?? loc("Entered manually"), isManual: true
        )
        context.insert(point)
        point.watch = watch
        recomputeCurrentValue(for: watch)
        watch.touch(now: now)
        try context.save()
        return point
    }

    /// Removes an estimate from history (a correction). The purchase point can't be removed here.
    static func deleteEstimate(_ point: PricePoint, in context: ModelContext, now: Date = .now) throws {
        guard point.source != .purchase else { throw ValuationError.cannotDeletePurchase }
        let watch = point.watch
        context.delete(point)
        try context.save()
        if let watch {
            recomputeCurrentValue(for: watch)
            watch.touch(now: now)
            try context.save()
        }
    }

    // MARK: Provider data

    /// Stores a provider quote in history and applies it as the current value only when policy allows.
    @discardableResult
    static func apply(_ quote: MarketQuote, to watch: Watch, in context: ModelContext, now: Date = .now) throws -> QuoteOutcome {
        // A provider is outside our control: reject nonsense instead of storing it in the user's history.
        guard quote.value > 0 else { throw ValuationError.invalidValue }
        guard quote.date <= now.addingTimeInterval(86_400) else { throw ValuationError.futureDate }
        let duplicate = watch.allPricePoints.contains {
            $0.source == quote.source && $0.date == quote.date && $0.value == quote.value && $0.currency == quote.currency
        }
        if duplicate { return .duplicate }

        let point = PricePoint(
            date: quote.date, value: quote.value, currency: quote.currency, source: quote.source,
            sourceDescription: quote.sourceDescription, isManual: false
        )
        context.insert(point)
        point.watch = watch

        let hasManual = watch.allPricePoints.contains { $0.isManual && $0.source != .purchase && $0.currency == watch.valuationCurrency }
        recomputeCurrentValue(for: watch)
        watch.touch(now: now)
        try context.save()

        if quote.currency != watch.valuationCurrency { return .currencyMismatch }
        return hasManual ? .keptManualValue : .updated
    }

    /// Asks a provider for the watch's current value. Only providers that report themselves live
    /// should be offered in the UI; the manual provider returns nothing.
    static func refresh(
        _ watch: Watch,
        using provider: any MarketDataProvider,
        in context: ModelContext
    ) async throws -> QuoteOutcome? {
        let identity = WatchIdentity(brand: watch.brand, model: watch.model, reference: watch.reference)
        guard let quote = try await provider.currentValue(for: identity) else { return nil }
        return try apply(quote, to: watch, in: context)
    }

    // MARK: Derived values

    /// Re-derives the cached current value from history using the policy above.
    static func recomputeCurrentValue(for watch: Watch) {
        let estimates = watch.allPricePoints.filter { $0.source != .purchase && $0.currency == watch.valuationCurrency }
        let manual = estimates.filter(\.isManual)
        let pool = manual.isEmpty ? estimates : manual
        watch.currentEstimatedValue = pool.max { ($0.date, $0.createdAt) < ($1.date, $1.createdAt) }?.value
    }

    /// The most recent estimate of any kind (what "last updated" refers to).
    static func latestEstimate(of watch: Watch) -> PricePoint? {
        watch.allPricePoints.filter { $0.source != .purchase }.max { ($0.date, $0.createdAt) < ($1.date, $1.createdAt) }
    }

    static func isStale(_ watch: Watch, now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard let latest = latestEstimate(of: watch),
              let threshold = calendar.date(byAdding: .day, value: -staleAfterDays, to: now)
        else { return false }
        return latest.date < threshold
    }
}
