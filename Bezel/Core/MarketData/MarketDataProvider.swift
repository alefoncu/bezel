import Foundation
import CoreGraphics

/// What a provider needs to know to value a watch. Deliberately excludes serial numbers,
/// prices paid and anything else private to the collector.
struct WatchIdentity: Sendable, Hashable {
    var brand: String
    var model: String
    var reference: String
    var dial: String? = nil
}

struct CatalogPhoto: Sendable {
    let image: CGImage
    let source: URL
}

/// An *estimate* of market value, never a transaction price.
struct MarketQuote: Sendable, Hashable {
    var value: Decimal
    var currency: String
    var date: Date
    var source: PriceSource
    var sourceDescription: String
    var confidence: MarketConfidence?
}

struct MarketMetadata: Sendable, Hashable {
    var providerName: String
    /// `false` for manual and mock providers: the app must not present them as live monitoring.
    var isLive: Bool
    var lastUpdated: Date?
}

enum MarketDataError: Error, Sendable, Equatable {
    case unavailable
    case unknownWatch
}

/// Source of market information. Views never reference a concrete provider;
/// a licensed provider can be added later without touching the UI. No scraping.
protocol MarketDataProvider: Sendable {
    var id: String { get }
    var displayName: String { get }

    func searchWatch(matching query: String) async throws -> [WatchIdentity]
    func currentValue(for watch: WatchIdentity) async throws -> MarketQuote?
    func currentValue(for watch: WatchIdentity, currency: String) async throws -> MarketQuote?
    func catalogPhoto(for watch: WatchIdentity, maxPixelSize: Int) async throws -> CatalogPhoto?
    func priceHistory(for watch: WatchIdentity, since: Date) async throws -> [MarketQuote]
    func marketMetadata(for watch: WatchIdentity) async throws -> MarketMetadata?
}

extension MarketDataProvider {
    func currentValue(for watch: WatchIdentity, currency: String) async throws -> MarketQuote? {
        try await currentValue(for: watch)
    }

    func catalogPhoto(for watch: WatchIdentity, maxPixelSize: Int) async throws -> CatalogPhoto? { nil }
}
