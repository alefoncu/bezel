import Foundation

/// Deterministic fake data for development, previews and tests. Quotes are labelled as mock
/// and low confidence; this provider is never wired up as the app's live provider.
struct MockMarketDataProvider: MarketDataProvider {
    let id = "mock"
    let displayName = "Mock Data"

    private static let catalogue: [WatchIdentity] = [
        WatchIdentity(brand: "Rolex", model: "Submariner Date", reference: "126610LV"),
        WatchIdentity(brand: "Omega", model: "Speedmaster Professional", reference: "310.30.42.50.01.001"),
        WatchIdentity(brand: "Vacheron Constantin", model: "Overseas Dual Time", reference: "7900V/110A-B333"),
        WatchIdentity(brand: "Grand Seiko", model: "Snowflake", reference: "SBGA211"),
    ]

    func searchWatch(matching query: String) async throws -> [WatchIdentity] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return [] }
        return Self.catalogue.filter {
            $0.brand.localizedStandardContains(trimmed)
                || $0.model.localizedStandardContains(trimmed)
                || $0.reference.localizedStandardContains(trimmed)
        }
    }

    func currentValue(for watch: WatchIdentity) async throws -> MarketQuote? {
        MarketQuote(
            value: Self.baseValue(for: watch),
            currency: "EUR",
            date: .now,
            source: .mock,
            sourceDescription: "Mock data. Not a real market value.",
            confidence: .low
        )
    }

    func priceHistory(for watch: WatchIdentity, since: Date) async throws -> [MarketQuote] {
        let calendar = Calendar.current
        let base = NSDecimalNumber(decimal: Self.baseValue(for: watch)).doubleValue
        var quotes: [MarketQuote] = []
        var date = calendar.startOfDay(for: since)
        var index = 0
        while date <= .now {
            // Gentle deterministic wave around the base value.
            let factor = 1 + 0.04 * sin(Double(index) / 3.0 + Double(Self.stableHash(watch.reference) % 7))
            quotes.append(MarketQuote(
                value: Decimal((base * factor / 50).rounded() * 50),
                currency: "EUR",
                date: date,
                source: .mock,
                sourceDescription: "Mock data. Not a real market value.",
                confidence: .low
            ))
            guard let next = calendar.date(byAdding: .month, value: 1, to: date) else { break }
            date = next
            index += 1
        }
        return quotes
    }

    func marketMetadata(for watch: WatchIdentity) async throws -> MarketMetadata? {
        MarketMetadata(providerName: displayName, isLive: false, lastUpdated: nil)
    }

    private static func baseValue(for watch: WatchIdentity) -> Decimal {
        Decimal(5_000 + Int(stableHash(watch.reference) % 400) * 50)
    }

    /// `Hasher` is randomly seeded per launch; this keeps mock values stable.
    private static func stableHash(_ string: String) -> UInt64 {
        string.utf8.reduce(5381 as UInt64) { ($0 &* 33) &+ UInt64($1) }
    }
}
