import Foundation

/// Default V1 provider: values are entered by the user and stored as `PricePoint`s,
/// so there is nothing to fetch. It reports itself as non-live.
struct ManualMarketDataProvider: MarketDataProvider {
    let id = "manual"
    let displayName = loc("Manual")

    func searchWatch(matching query: String) async throws -> [WatchIdentity] { [] }
    func currentValue(for watch: WatchIdentity) async throws -> MarketQuote? { nil }
    func priceHistory(for watch: WatchIdentity, since: Date) async throws -> [MarketQuote] { [] }

    func marketMetadata(for watch: WatchIdentity) async throws -> MarketMetadata? {
        MarketMetadata(providerName: displayName, isLive: false, lastUpdated: nil)
    }
}
