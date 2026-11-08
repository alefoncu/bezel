import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct WearInsightsTests {
    private let calendar = Calendar(identifier: .gregorian)
    /// Noon on 15 Jun 2027.
    private var now: Date { calendar.date(from: DateComponents(year: 2027, month: 6, day: 15, hour: 12)) ?? .now }
    private func day(_ offset: Int, hour: Int = 0) -> Date {
        let base = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) ?? now
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: base) ?? base
    }

    private func makeWatch(_ context: ModelContext, _ name: String, price: Decimal? = nil, boughtDaysAgo: Int = 400, value: Decimal? = nil) throws -> Watch {
        var draft = WatchDraft(currency: "EUR")
        draft.brand = "Rolex"; draft.model = name
        draft.hasPurchaseDate = true; draft.purchaseDate = day(-boughtDaysAgo)
        draft.purchasePrice = price; draft.currentEstimatedValue = value
        return try WatchEditor.create(from: draft, in: context, now: day(-boughtDaysAgo))
    }

    // MARK: WearService

    @Test func oneEntryPerWatchPerDayAndOneClickToggle() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context, "Submariner")

        #expect(!WearService.isWorn(watch, on: now, calendar: calendar))
        #expect(try WearService.toggleToday(watch, in: context, now: now, calendar: calendar))
        #expect(WearService.isWorn(watch, on: now, calendar: calendar))
        #expect(watch.allWearLogs.count == 1 && watch.allWearLogs.first?.date == day(0))

        // Logging again the same day updates the entry instead of adding a second.
        try WearService.wear(watch, on: now, start: day(0, hour: 8), end: day(0, hour: 18), notes: "Dinner", in: context, now: now, calendar: calendar)
        #expect(watch.allWearLogs.count == 1)
        #expect(watch.allWearLogs.first?.notes == "Dinner" && watch.allWearLogs.first?.startTime == day(0, hour: 8))

        #expect(try !WearService.toggleToday(watch, in: context, now: now, calendar: calendar))      // second click takes it back off
        #expect(watch.allWearLogs.isEmpty)

        // Two different watches can both be worn on one day.
        let other = try makeWatch(context, "Datejust")
        try WearService.wear(watch, on: now, in: context, now: now, calendar: calendar)
        try WearService.wear(other, on: now, in: context, now: now, calendar: calendar)
        #expect(try context.fetchCount(FetchDescriptor<WearLog>()) == 2)
    }

    @Test func validationRejectsFutureDaysBadTimesAndDreams() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context, "Submariner")

        #expect(throws: WearError.self) { try WearService.wear(watch, on: self.day(1), in: context, now: self.now, calendar: self.calendar) }
        #expect(throws: WearError.self) {
            try WearService.wear(watch, on: self.day(-1), start: self.day(-1, hour: 18), end: self.day(-1, hour: 8),
                                 in: context, now: self.now, calendar: self.calendar)
        }
        var dream = DreamWatchDraft(currency: "EUR"); dream.brand = "A"; dream.model = "B"
        let wish = try DreamWatchEditor.create(dream, in: context, now: now)
        #expect(throws: WearError.self) { try WearService.wear(wish, on: self.now, in: context, now: self.now, calendar: self.calendar) }
        #expect(watch.allWearLogs.isEmpty && wish.allWearLogs.isEmpty)

        // A past day is fine, and a late-evening "today" counts as today, not tomorrow.
        try WearService.wear(watch, on: day(-30), in: context, now: now, calendar: calendar)
        #expect(WearService.isWorn(watch, on: day(-30, hour: 15), calendar: calendar))
        try WearService.wear(watch, on: day(0, hour: 23), in: context, now: day(0, hour: 23), calendar: calendar)
        #expect(watch.allWearLogs.count == 2)
    }

    // MARK: Wear statistics

    @Test func daysWornAndFrequency() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context, "Submariner", boughtDaysAgo: 400)
        // Worn on 10 consecutive days ending today, plus last year (outside "this year").
        for offset in 0..<10 { try WearService.wear(watch, on: day(-offset), in: context, now: now, calendar: calendar) }
        let lastYear = calendar.date(from: DateComponents(year: 2026, month: 12, day: 20)) ?? now
        try WearService.wear(watch, on: lastYear, in: context, now: now, calendar: calendar)

        #expect(WearStatistics.daysWornThisYear(watch, now: now, calendar: calendar) == 10)
        let frequency = WearStatistics.recentFrequency(watch, window: 90, now: now, calendar: calendar)
        #expect(frequency.worn == 10 && frequency.of == 90)

        // A watch owned for only 5 days is measured against those 5 days, not 90.
        let recent = try makeWatch(context, "New", boughtDaysAgo: 4)
        try WearService.wear(recent, on: day(0), in: context, now: now, calendar: calendar)
        let recentFrequency = WearStatistics.recentFrequency(recent, window: 90, now: now, calendar: calendar)
        #expect(recentFrequency.worn == 1 && recentFrequency.of == 5)
    }

    @Test func overviewRanksSharesAndPicksMostAndLeastWorn() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let heavy = try makeWatch(context, "Heavy", price: 9_000, boughtDaysAgo: 300)
        let light = try makeWatch(context, "Light", price: 5_000, boughtDaysAgo: 300)
        let never = try makeWatch(context, "Never", price: 3_000, boughtDaysAgo: 300)
        let brandNew = try makeWatch(context, "Brand New", boughtDaysAgo: 5)           // too new to call "least worn"
        for offset in 0..<12 { try WearService.wear(heavy, on: day(-offset), in: context, now: now, calendar: calendar) }
        for offset in [3, 40] { try WearService.wear(light, on: day(-offset), in: context, now: now, calendar: calendar) }

        let overview = WearStatistics.overview(for: [heavy, light, never, brandNew], period: .thisYear, now: now, calendar: calendar)
        #expect(overview.totalDays == 14)
        #expect(overview.summaries.map(\.name) == ["Rolex Heavy", "Rolex Light", "Rolex Brand New", "Rolex Never"].sorted { a, b in
            let order = ["Rolex Heavy": 12, "Rolex Light": 2, "Rolex Brand New": 0, "Rolex Never": 0]
            return order[a] != order[b] ? (order[a] ?? 0) > (order[b] ?? 0) : a < b
        })
        let heavySummary = try #require(overview.summaries.first { $0.id == heavy.id })
        #expect(heavySummary.days == 12 && abs(heavySummary.share - 12.0 / 14.0) < 1e-9)
        #expect(overview.mostWorn?.id == heavy.id)
        #expect(overview.leastWorn?.id == never.id)                                   // owned long enough, never worn
        #expect(overview.summaries.reduce(0.0) { $0 + $1.share } > 0.999)

        // Cost per wear: price over all-time wear days.
        #expect(heavySummary.costPerWear == Optional(Decimal(750)))
        #expect(overview.summaries.first { $0.id == never.id }?.costPerWear == nil)

        // A single watch can't be both most and least worn; archived and dream watches are ignored.
        let solo = WearStatistics.overview(for: [heavy], period: .allTime, now: now, calendar: calendar)
        #expect(solo.mostWorn?.id == heavy.id && solo.leastWorn == nil)
        try WatchEditor.setArchived(true, for: [light], in: context)
        #expect(WearStatistics.overview(for: [heavy, light], period: .thisYear, now: now, calendar: calendar).summaries.count == 1)
    }

    @Test func periodsAreScopedCorrectly() throws {
        #expect(InsightsPeriod.allTime.start(now: now, calendar: calendar) == nil)
        #expect(InsightsPeriod.thisYear.start(now: now, calendar: calendar) == calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))
        #expect(InsightsPeriod.last12Months.start(now: now, calendar: calendar) == calendar.date(from: DateComponents(year: 2026, month: 6, day: 15)))

        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context, "Submariner", boughtDaysAgo: 900)
        for date in [day(-10), day(-200), day(-500)] { try WearService.wear(watch, on: date, in: context, now: now, calendar: calendar) }
        func days(_ period: InsightsPeriod) -> Int? {
            WearStatistics.overview(for: [watch], period: period, now: now, calendar: calendar).summaries.first?.days
        }
        #expect(days(.thisYear) == 1)          // only 10 days ago is in 2027
        #expect(days(.last12Months) == 2)      // plus 200 days ago (Nov 2026)
        #expect(days(.allTime) == 3)           // plus 500 days ago
    }

    // MARK: Collection insights

    @Test func insightsOnTheSampleCollection() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext)
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let insights = CollectionInsightsCalculator.compute(for: watches, currency: "EUR")

        #expect(insights.summary.watchCount == 7)
        #expect(insights.mostValuable?.name == "Vacheron Constantin Overseas")   // 21,800 beats the GMT's 17,800
        #expect(insights.highestAppreciation?.name == "Rolex GMT-Master II")           // +25.4%
        #expect(insights.largestDepreciation?.name == "Hublot Classic Fusion")         // −27.9%
        #expect((insights.highestAppreciation?.fraction ?? 0) > 0 && (insights.largestDepreciation?.fraction ?? 0) < 0)

        let average = try #require(insights.averageValue)
        #expect(average == insights.summary.currentValue / 7)

        #expect(insights.brandAllocation.first?.label == "Rolex")
        #expect(insights.brandAllocation.first?.count == 3)
        #expect(abs(insights.brandAllocation.reduce(0.0) { $0 + $1.share } - 1) < 1e-9)
        #expect(insights.movementAllocation.map(\.label).contains("Manual"))           // the Speedmaster
        #expect(abs(insights.movementAllocation.reduce(0.0) { $0 + $1.share } - 1) < 1e-9)

        #expect(insights.acquisitions.map(\.count).reduce(0, +) == 7)
        #expect(insights.acquisitions == insights.acquisitions.sorted { $0.year < $1.year })
        #expect(insights.mostAccurate != nil && insights.mostStable != nil)
        #expect(abs(insights.mostAccurate?.rate ?? 99) <= 3)                           // the Overseas runs at about +0.4 s/day
        let next = try #require(insights.nextService)
        #expect(next.title == "Full service" && next.watchName.contains("Speedmaster"))   // due next month, before the Datejust's
    }

    @Test func insightsLeaveOutWhatTheyCannotCompare() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let gainer = try makeWatch(context, "Gainer", price: 1_000, value: 1_500)
        let loser = try makeWatch(context, "Loser", price: 2_000, value: 1_600)
        let unvalued = try makeWatch(context, "Unvalued", price: 4_000)
        var usd = WatchDraft(currency: "USD"); usd.brand = "X"; usd.model = "Dollar"; usd.purchasePrice = 500; usd.currentEstimatedValue = 900
        let foreign = try WatchEditor.create(from: usd, in: context)

        let insights = CollectionInsightsCalculator.compute(for: [gainer, loser, unvalued, foreign], currency: "EUR")
        #expect(insights.mostValuable?.name == "Rolex Loser")                           // 1,600 vs 1,500
        #expect(insights.highestAppreciation?.name == "Rolex Gainer" && insights.largestDepreciation?.name == "Rolex Loser")
        #expect(insights.averageValue == 1_550)                                        // two valued EUR watches only
        #expect(insights.brandAllocation.count == 1 && insights.brandAllocation.first?.count == 2)
        #expect(insights.summary.unvaluedCount == 1 && insights.summary.otherCurrencyCount == 1)
        #expect(insights.mostAccurate == nil && insights.nextService == nil)           // no data, no claim

        // Nothing appreciated or depreciated: no "highest appreciation" invented.
        let flat = try makeWatch(context, "Flat", price: 1_000, value: 1_000)
        let flatOnly = CollectionInsightsCalculator.compute(for: [flat], currency: "EUR")
        #expect(flatOnly.highestAppreciation == nil && flatOnly.largestDepreciation == nil)
        #expect(CollectionInsightsCalculator.compute(for: [], currency: "EUR").averageValue == nil)
    }

    @Test func acquisitionsSumSpendInTheChosenCurrencyOnly() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let a = try makeWatch(context, "A", price: 1_000, boughtDaysAgo: 400)
        let b = try makeWatch(context, "B", price: 2_000, boughtDaysAgo: 395)
        var usd = WatchDraft(currency: "USD"); usd.brand = "X"; usd.model = "C"; usd.purchasePrice = 700
        usd.hasPurchaseDate = true; usd.purchaseDate = day(-398)
        let c = try WatchEditor.create(from: usd, in: context)
        let years = CollectionInsightsCalculator.compute(for: [a, b, c], currency: "EUR").acquisitions
        #expect(years.map(\.count).reduce(0, +) == 3)
        #expect(years.map(\.spend).reduce(0, +) == 3_000)                              // the dollar purchase is counted but not summed
    }

    // MARK: Router

    @Test func routerWearActionsFollowTheSelectedOrTimingWatch() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context, "Submariner")
        let router = AppRouter(section: .myWatches)
        router.modelContext = context

        #expect(!router.canPerform(.logWear) && !router.canPerform(.logWearOnDate))       // nothing selected
        router.selectedWatchIDs = [watch.id]
        #expect(router.canPerform(.logWear))
        router.perform(.logWear)
        #expect(WearService.isWorn(watch))
        router.perform(.logWear)                                                          // the menu item never removes a day
        #expect(watch.allWearLogs.count == 1)

        router.perform(.logWearOnDate)
        #expect(router.activeSheet == .wearLog(watch.id))

        router.selectedWatchIDs = []
        router.section = .timing
        router.timingWatchID = watch.id
        #expect(router.canPerform(.logWear))                                              // the Timing section's own watch
        router.section = .dreamCollection
        router.selectedWatchIDs = [watch.id]
        #expect(!router.canPerform(.logWear))                                             // dreams can't be worn

        router.section = .overview
        let other = try makeWatch(context, "Datejust")
        router.wearToday([watch.id, other.id])
        #expect(WearService.isWorn(other) && watch.allWearLogs.count == 1)
    }
}
