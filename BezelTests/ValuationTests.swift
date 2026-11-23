import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct ValuationTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)      // fixed reference date
    private let calendar = Calendar(identifier: .gregorian)

    private func day(_ offset: Int) -> Date { now.addingTimeInterval(Double(offset) * 86_400) }

    private func makeWatch(_ context: ModelContext) throws -> Watch {
        var draft = WatchDraft(currency: "EUR")
        draft.brand = "Rolex"; draft.model = "Submariner"
        return try WatchEditor.create(from: draft, in: context)
    }

    private func quote(_ value: Decimal, daysAgo: Int, source: PriceSource = .provider, currency: String = "EUR") -> MarketQuote {
        MarketQuote(value: value, currency: currency, date: day(-daysAgo), source: source,
                    sourceDescription: "Test provider", confidence: .medium)
    }

    // MARK: MarketValueService

    @Test func manualValuationAppendsValidatesAndUpdatesCurrentValue() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)

        try MarketValueService.recordManual(value: 10_000, date: day(-30), for: watch, in: context, now: now)
        try MarketValueService.recordManual(value: 11_000, date: day(-1), note: "Dealer chat", for: watch, in: context, now: now)
        #expect(watch.currentEstimatedValue == 11_000)
        #expect(watch.allPricePoints.count == 2)
        #expect(watch.allPricePoints.contains { $0.sourceDescription == "Dealer chat" && $0.isManual })

        #expect(throws: ValuationError.self) { try MarketValueService.recordManual(value: 0, date: day(-1), for: watch, in: context, now: now) }
        #expect(throws: ValuationError.self) { try MarketValueService.recordManual(value: 5, date: day(1), for: watch, in: context, now: now) }
        #expect(watch.allPricePoints.count == 2)
    }

    @Test func backdatedValuationDoesNotReplaceNewerCurrentValue() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        try MarketValueService.recordManual(value: 12_000, date: day(-5), for: watch, in: context, now: now)
        try MarketValueService.recordManual(value: 9_000, date: day(-400), for: watch, in: context, now: now)
        #expect(watch.currentEstimatedValue == 12_000)
        #expect(watch.allPricePoints.count == 2)
    }

    @Test func providerQuoteNeverOverwritesManualValue() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)

        #expect(try MarketValueService.apply(quote(10_000, daysAgo: 10), to: watch, in: context, now: now) == .updated)
        #expect(watch.currentEstimatedValue == 10_000)

        try MarketValueService.recordManual(value: 11_500, date: day(-20), for: watch, in: context, now: now)
        #expect(watch.currentEstimatedValue == 11_500)

        // A newer automatic quote is stored but does not replace the user's value.
        #expect(try MarketValueService.apply(quote(13_000, daysAgo: 1), to: watch, in: context, now: now) == .keptManualValue)
        #expect(watch.currentEstimatedValue == 11_500)
        #expect(watch.allPricePoints.count == 3)

        #expect(try MarketValueService.apply(quote(13_000, daysAgo: 1), to: watch, in: context, now: now) == .duplicate)
        #expect(watch.allPricePoints.count == 3)
    }

    @Test func listingMedianUpdatesTheCurrentValueAndPreservesTheManualEstimate() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        try MarketValueService.recordManual(value: 10_500, date: day(-2), for: watch, in: context, now: now)

        let first = quote(11_000, daysAgo: 1, source: .listingMarket)
        #expect(try MarketValueService.apply(first, to: watch, in: context, now: now) == .updated)
        var repeatQuote = first
        repeatQuote.date.addTimeInterval(60)
        #expect(try MarketValueService.apply(repeatQuote, to: watch, in: context, now: now) == .duplicate)

        let changed = quote(11_200, daysAgo: 0, source: .listingMarket)
        #expect(try MarketValueService.apply(changed, to: watch, in: context, now: now) == .updated)
        #expect(watch.currentEstimatedValue == 11_200)
        #expect(watch.allPricePoints.contains { $0.isManual && $0.value == 10_500 })
    }

    @Test func catalogMatchingUsesTheDialToDisambiguateReferenceVariants() {
        let brand = DialsMarketDataProvider.Model.Group(name: "Rolex", slug: "rolex")
        let series = DialsMarketDataProvider.Model.Group(name: "Daytona", slug: "daytona")
        let models = [
            DialsMarketDataProvider.Model(name: "Daytona / White / Oyster", referenceNumber: "126500LN-0001",
                                         slug: "white", thumbnailUrl: nil, brand: brand, series: series),
            DialsMarketDataProvider.Model(name: "Daytona / Black / Oyster", referenceNumber: "126500LN-0002",
                                         slug: "black", thumbnailUrl: nil, brand: brand, series: series),
        ]
        var identity = WatchIdentity(brand: "Rolex", model: "Daytona", reference: "126500ln", dial: "Negro")
        #expect(DialsMarketDataProvider.exactModel(for: identity, in: models)?.slug == "black")
        identity.dial = nil
        #expect(DialsMarketDataProvider.exactModel(for: identity, in: models) == nil)
        identity.brand = "Other"
        #expect(DialsMarketDataProvider.exactModel(for: identity, in: models) == nil)
    }

    @Test func chrono24DetailArchiveReadsTheOriginalPhotoAndEuroValue() throws {
        let image = Data([0xff, 0xd8, 0xff])
        let src = "https://cdn2.chrono24.com/images/watchcollection/example-Square500.jpg"
        let html = """
        <a href="/user/watch-collection/followed-watches.htm" class="wt-itemdetail-backtooverview-btn">Volver</a>
        <h1 class="wt-itemdetail-title h3 m-b-0">Example Model &amp; Co</h1>
        <p>Número de referencia</p><strong>AB.123</strong>
        <p class="h3 m-y-0">12&nbsp;345&nbsp;€ <button aria-label="Valor estimado" class="wt-itemdetail-showinfo-btn">i</button></p>
        <img alt="Image 1" class="loaded" src="\(src)">
        """
        let data = try PropertyListSerialization.data(fromPropertyList: [
            "WebMainResource": [
                "WebResourceURL": "https://www.chrono24.es/user/watch-collection/view-item.htm?itemId=1",
                "WebResourceData": Data(html.utf8),
            ],
            "WebSubresources": [
                ["WebResourceURL": src, "WebResourceMIMEType": "image/jpeg", "WebResourceData": image],
            ],
        ], format: .binary, options: 0)

        let archive = try Chrono24Archive.parse(data, date: Date(timeIntervalSince1970: 1_700_000_000))
        #expect(archive.suggestedBrand == "Example")
        #expect(archive.suggestedModel == "Model & Co")
        #expect(archive.reference == "AB.123")
        #expect(archive.isFollowed)
        #expect(archive.amount == 12_345)
        #expect(archive.currency == "EUR")
        #expect(archive.image == image)
    }

    @Test func importingTheSameChrono24ReferencePreservesTheWatchAndItsHistory() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let storage = FileImageStorage(directory: .temporaryDirectory)
        let archive = Chrono24Archive(title: "Example Example Watch", reference: "AB.123", isFollowed: true,
                                     amount: 12_345, currency: "EUR", image: nil, date: .now)
        let first = try archive.importWatch(brand: "Example", model: "Example Watch", reference: "AB.123",
                                            context: context, storage: storage)
        first.notes = "Personal note"
        try context.save()
        let second = try archive.importWatch(brand: "Example", model: "Alternate listing name", reference: "ab123",
                                             context: context, storage: storage)
        #expect(first.id == second.id)
        #expect(second.notes == "Personal note")
        #expect(second.ownershipStatus == .dream)
        #expect(second.allPricePoints.count == 1)
        #expect(second.currentEstimatedValue == 12_345)
    }

    @Test func foreignCurrencyQuoteIsHistoryOnly() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        #expect(try MarketValueService.apply(quote(9_000, daysAgo: 1, currency: "USD"), to: watch, in: context, now: now) == .currencyMismatch)
        #expect(watch.currentEstimatedValue == nil)
    }

    @Test func deletingEstimateRecomputesButPurchaseIsProtected() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        var draft = WatchDraft(currency: "EUR")
        draft.brand = "Omega"; draft.model = "Speedmaster"; draft.purchasePrice = 6_000
        let watch = try WatchEditor.create(from: draft, in: context)
        let older = try MarketValueService.recordManual(value: 6_500, date: day(-60), for: watch, in: context, now: now)
        let newer = try MarketValueService.recordManual(value: 7_000, date: day(-2), for: watch, in: context, now: now)
        #expect(watch.currentEstimatedValue == 7_000)

        try MarketValueService.deleteEstimate(newer, in: context, now: now)
        #expect(watch.currentEstimatedValue == 6_500)
        try MarketValueService.deleteEstimate(older, in: context, now: now)
        #expect(watch.currentEstimatedValue == nil)

        let purchase = try #require(watch.allPricePoints.first { $0.source == .purchase })
        #expect(throws: ValuationError.self) { try MarketValueService.deleteEstimate(purchase, in: context, now: now) }
    }

    @Test func staleDetectionUsesLatestEstimateOnly() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        #expect(!MarketValueService.isStale(watch, now: now, calendar: calendar))      // no estimate: missing, not stale
        try MarketValueService.recordManual(value: 1_000, date: day(-200), for: watch, in: context, now: now)
        #expect(MarketValueService.isStale(watch, now: now, calendar: calendar))
        try MarketValueService.recordManual(value: 1_100, date: day(-10), for: watch, in: context, now: now)
        #expect(!MarketValueService.isStale(watch, now: now, calendar: calendar))
    }

    @Test func refreshWithManualProviderChangesNothing() async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let outcome = try await MarketValueService.refresh(watch, using: ManualMarketDataProvider(), in: context)
        #expect(outcome == nil)
        #expect(watch.allPricePoints.isEmpty)
    }

    // MARK: Value history

    @Test func clipCarriesLastValueIntoRange() {
        let points = [ValuePoint(date: day(-400), value: 100), ValuePoint(date: day(-100), value: 120), ValuePoint(date: day(-10), value: 130)]
        let clipped = ValueHistory.clip(points, to: .sixMonths, now: now, calendar: calendar)
        #expect(clipped.count == 3)                       // carried start + two inside
        #expect(clipped.first?.value == 100)
        #expect(clipped.first?.date == HistoryRange.sixMonths.startDate(now: now, calendar: calendar))
        #expect(ValueHistory.clip(points, to: .all, now: now).count == 3)
        #expect(ValueHistory.clip(points, to: .oneMonth, now: now, calendar: calendar).map(\.value) == [120, 130])
    }

    @Test func downsampleBoundsCountAndKeepsEndpoints() {
        let points = (0..<5_000).map { ValuePoint(date: day($0 - 5_000), value: Double($0)) }
        let reduced = ValueHistory.downsample(points, maxCount: 100)
        #expect(reduced.count <= 100)
        #expect(reduced.first == points.first)
        #expect(reduced.last == points.last)
        #expect(reduced == reduced.sorted { $0.date < $1.date })
        #expect(ValueHistory.downsample(Array(points.prefix(50)), maxCount: 100).count == 50)
    }

    // MARK: Portfolio history

    private func valuation(entered: Int, left: Int? = nil, cost: Double?, _ points: [(Int, Double)], currency: String = "EUR") -> WatchValuation {
        WatchValuation(id: UUID(), currency: currency, entered: day(entered), left: left.map(day), cost: cost,
                       points: points.map { ValuePoint(date: day($0.0), value: $0.1) })
    }

    @Test func portfolioCountsWatchesOnlyWhileInCollection() {
        let a = valuation(entered: -300, cost: 1_000, [(-300, 1_000), (-100, 1_200)])
        let b = valuation(entered: -50, cost: 2_000, [(-50, 2_000), (-10, 2_100)])            // bought later
        let c = valuation(entered: -300, left: -200, cost: 500, [(-300, 500), (-250, 600)])   // archived
        let series = PortfolioHistory.series([a, b, c], range: .all, now: now, calendar: calendar, sampleCount: 301)

        func total(at offset: Int) -> Double? {
            series.points.first { abs($0.date.timeIntervalSince(day(offset))) < 43_200 }?.value
        }
        #expect(total(at: -280) == Optional(1_500.0))            // c valued at 500 until its 600 point at -250
        #expect(total(at: -220) == Optional(1_600.0))
        #expect(total(at: -150) == Optional(1_000.0))                  // c gone, b not yet bought
        #expect(total(at: -20) == Optional(3_200.0))           // b joined
        #expect(series.points.last?.value == Optional(3_300.0))
        #expect(series.notes.contains { $0.contains("added during this period") })
    }

    @Test func allTimePerformanceIsGainOverCostAndRangePerformanceIgnoresPurchases() {
        let a = valuation(entered: -300, cost: 1_000, [(-300, 1_000), (-100, 1_200)])
        let b = valuation(entered: -50, cost: 2_000, [(-50, 2_000), (-10, 2_100)])

        let all = PortfolioHistory.series([a, b], range: .all, now: now, calendar: calendar).performance
        #expect(all?.change == Optional(300.0))
        #expect(abs((all?.fraction ?? 0) - 300.0 / 3_000.0) < 1e-9)

        // Past month: both were owned throughout; a is flat, b rose by 100.
        let month = PortfolioHistory.series([a, b], range: .oneMonth, now: now, calendar: calendar).performance
        #expect(month?.change == Optional(100.0))
        let sixMonths = PortfolioHistory.series([a, b], range: .sixMonths, now: now, calendar: calendar).performance
        // Past 6 months: b was bought inside the period, so only a counts; buying b is not performance.
        #expect(sixMonths?.change == Optional(200.0))
        #expect(abs((sixMonths?.fraction ?? 0) - 0.2) < 1e-9)
    }

    @Test func missingDataMarksSeriesPartial() {
        let withData = valuation(entered: -100, cost: 1_000, [(-100, 1_000)])
        let noData = valuation(entered: -100, cost: 500, [])
        let series = PortfolioHistory.series([withData, noData], range: .all, now: now, calendar: calendar)
        #expect(series.isPartial)
        #expect(series.notes.contains { $0.contains("no value data") })
        #expect(series.points.allSatisfy { $0.value == 1_000.0 })
    }

    @Test func emptyPortfolioYieldsEmptySeries() {
        let series = PortfolioHistory.series([], range: .oneYear, now: now)
        #expect(series.points.isEmpty && series.performance == nil && !series.isPartial)
    }

    @Test func snapshotsExcludeOtherCurrenciesAndDreams() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext)
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let eur = PortfolioHistory.snapshots(from: watches, currency: "EUR")
        #expect(eur.items.count == 7)                      // 7 owned, 2 dream watches ignored
        #expect(eur.excluded == 0)
        let usd = PortfolioHistory.snapshots(from: watches, currency: "USD")
        #expect(usd.items.isEmpty)
        #expect(usd.excluded == 7)

        let series = PortfolioHistory.series(eur.items, range: .all)
        #expect(series.points.count > 10)
        let summary = PortfolioCalculator.summary(for: watches, currency: "EUR")
        let last = try #require(series.points.last)
        #expect(abs(last.value - NSDecimalNumber(decimal: summary.currentValue).doubleValue) < 1)   // history ends at today's value
    }

    @Test func staleValuationRaisesAttention() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        try MarketValueService.recordManual(value: 1_000, date: day(-300), for: watch, in: context, now: now)
        let items = AttentionService.items(for: [watch], now: now, calendar: calendar)
        #expect(items.contains { $0.kind == .staleValuation })
        #expect(!items.contains { $0.kind == .missingValuation })
    }
}
