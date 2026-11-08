import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct CollectionLogicTests {
    private func makeContainer() throws -> ModelContainer {
        try PersistenceController.makeInMemoryContainer()
    }

    private func draft(brand: String = "Rolex", model: String = "Submariner") -> WatchDraft {
        var d = WatchDraft(currency: "EUR")
        d.brand = brand
        d.model = model
        return d
    }

    // MARK: Portfolio

    @Test func portfolioSumsOnlyLikeForLike() throws {
        let container = try makeContainer()
        let context = container.mainContext
        var a = draft(model: "A"); a.purchasePrice = 10_000; a.currentEstimatedValue = 12_000
        var b = draft(model: "B"); b.purchasePrice = 5_000                       // no value
        var c = draft(model: "C"); c.currentEstimatedValue = 3_000               // no price
        var d = draft(model: "D"); d.currency = "USD"; d.purchasePrice = 1_000; d.currentEstimatedValue = 2_000
        let watches = try [a, b, c, d].map { try WatchEditor.create(from: $0, in: context) }

        let s = PortfolioCalculator.summary(for: watches, currency: "EUR")
        #expect(s.watchCount == 4)
        #expect(s.investedCapital == 15_000)
        #expect(s.currentValue == 15_000)
        #expect(s.gainLoss == 2_000)                       // only watch A is comparable
        #expect(abs((s.gainFraction ?? 0) - 0.2) < 1e-9)
        #expect(s.unvaluedCount == 1)
        #expect(s.otherCurrencyCount == 1)
    }

    @Test func portfolioIgnoresArchivedWatches() throws {
        let container = try makeContainer()
        var d = draft(); d.purchasePrice = 1_000; d.currentEstimatedValue = 1_500
        let watch = try WatchEditor.create(from: d, in: container.mainContext)
        try WatchEditor.setArchived(true, for: [watch], in: container.mainContext)
        let s = PortfolioCalculator.summary(for: [watch], currency: "EUR")
        #expect(s.watchCount == 0)
        #expect(s.currentValue == 0)
        #expect(s.gainFraction == nil)
    }

    // MARK: Editor / valuation history

    @Test func creatingWithPriceAndValueWritesBothPoints() throws {
        let container = try makeContainer()
        var d = draft(); d.purchasePrice = 10_000; d.currentEstimatedValue = 12_000
        d.hasPurchaseDate = true
        let watch = try WatchEditor.create(from: d, in: container.mainContext)
        let points = watch.allPricePoints
        #expect(points.count == 2)
        #expect(points.contains { $0.source == .purchase && $0.value == 10_000 })
        #expect(points.contains { $0.source == .manual && $0.value == 12_000 && $0.isManual })
        #expect(watch.currentEstimatedValue == 12_000)
    }

    @Test func changingValueAppendsAndNeverOverwrites() throws {
        let container = try makeContainer()
        let context = container.mainContext
        var d = draft(); d.currentEstimatedValue = 12_000
        let watch = try WatchEditor.create(from: d, in: context)

        d.currentEstimatedValue = 12_000                     // unchanged: no new point
        try WatchEditor.update(watch, from: d, in: context)
        #expect(watch.allPricePoints.count == 1)

        d.currentEstimatedValue = 13_500
        try WatchEditor.update(watch, from: d, in: context)
        #expect(watch.allPricePoints.count == 2)
        #expect(watch.currentEstimatedValue == 13_500)
        #expect(Set(watch.allPricePoints.map(\.value)) == [12_000, 13_500])

        d.currentEstimatedValue = nil                        // clearing keeps value and history
        try WatchEditor.update(watch, from: d, in: context)
        #expect(watch.currentEstimatedValue == 13_500)
        #expect(watch.allPricePoints.count == 2)
    }

    @Test func correctingPurchasePriceUpdatesSinglePurchasePoint() throws {
        let container = try makeContainer()
        let context = container.mainContext
        var d = draft(); d.purchasePrice = 10_000
        let watch = try WatchEditor.create(from: d, in: context)
        d.purchasePrice = 9_500
        try WatchEditor.update(watch, from: d, in: context)
        #expect(watch.allPricePoints.filter { $0.source == .purchase }.count == 1)
        #expect(watch.allPricePoints.first { $0.source == .purchase }?.value == 9_500)
        d.purchasePrice = nil
        try WatchEditor.update(watch, from: d, in: context)
        #expect(watch.allPricePoints.isEmpty)
    }

    @Test func draftRequiresBrandAndModelOnly() {
        var d = WatchDraft(currency: "EUR")
        #expect(!d.isValid)
        d.brand = "  Omega "
        #expect(!d.isValid)
        d.model = "Speedmaster"
        #expect(d.isValid)
    }

    @Test func draftRoundTripsThroughWatch() throws {
        let container = try makeContainer()
        var d = draft(); d.purchasedFrom = "Sample Dealer"; d.serialNumber = "X1"; d.boxStatus = .original
        let watch = try WatchEditor.create(from: d, in: container.mainContext)
        let copy = WatchDraft(watch: watch)
        #expect(copy.brand == "Rolex")
        #expect(copy.purchasedFrom == "Sample Dealer")
        #expect(copy.serialNumber == "X1")
        #expect(copy.boxStatus == .original)
    }

    @Test func archiveAndRestore() throws {
        let container = try makeContainer()
        let watch = try WatchEditor.create(from: draft(), in: container.mainContext)
        try WatchEditor.setArchived(true, for: [watch], in: container.mainContext)
        #expect(watch.ownershipStatus == .archived && watch.archivedAt != nil)
        try WatchEditor.setArchived(false, for: [watch], in: container.mainContext)
        #expect(watch.ownershipStatus == .owned && watch.archivedAt == nil)
    }

    // MARK: Attention

    @Test func attentionFlagsMissingValueDueTasksAndOldWatchesWithoutService() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let now = Date.now
        let calendar = Calendar.current

        var old = draft(model: "Old"); old.hasPurchaseDate = true
        old.purchaseDate = calendar.date(byAdding: .year, value: -8, to: now) ?? now
        old.currentEstimatedValue = 1_000
        let oldWatch = try WatchEditor.create(from: old, in: context)

        let overdueTask = ServiceTask(kind: .fullService, title: "Full service",
                                      dueDate: calendar.date(byAdding: .day, value: -10, to: now))
        context.insert(overdueTask)
        overdueTask.watch = oldWatch

        let fresh = try WatchEditor.create(from: draft(model: "Fresh"), in: context) // no value

        let items = AttentionService.items(for: [oldWatch, fresh], now: now)
        #expect(items.first?.kind == .serviceOverdue)
        #expect(items.contains { $0.kind == .noServiceHistory && $0.watchID == oldWatch.id })
        #expect(items.contains { $0.kind == .missingValuation && $0.watchID == fresh.id })
        #expect(!items.contains { $0.kind == .noServiceHistory && $0.watchID == fresh.id })
    }

    @Test func sampleCollectionShowsUpcomingServiceTasks() throws {
        let container = try makeContainer()
        try SampleData.populate(container.mainContext)
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let items = AttentionService.items(for: watches)
        #expect(items.filter { $0.kind == .serviceDue }.count == 2)
    }

    // MARK: Search

    @Test func globalSearchGroupsByKind() throws {
        let container = try makeContainer()
        try SampleData.populate(container.mainContext)
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let results = GlobalSearch.results(in: watches, query: "Sample Service Centre")
        #expect(results.watches.isEmpty)
        #expect(results.services.count == 1)
        #expect(GlobalSearch.results(in: watches, query: "126610").watches.count == 1)
        #expect(GlobalSearch.results(in: watches, query: "  ").isEmpty)
    }

    // MARK: Metrics

    @Test func gainRequiresMatchingCurrencies() throws {
        let container = try makeContainer()
        var d = draft(); d.purchasePrice = 1_000; d.currentEstimatedValue = 1_250
        let watch = try WatchEditor.create(from: d, in: container.mainContext)
        #expect(watch.gainLoss == 250)
        watch.valuationCurrency = "USD"
        #expect(watch.gainLoss == nil && watch.gainFraction == nil)
    }
}
