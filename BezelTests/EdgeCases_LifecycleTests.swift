import Foundation
import SwiftData
import Testing
@testable import Bezel

/// Lifecycles, state machines, time zones and regional formats.
@MainActor
struct EdgeCasesLifecycleTests {
    private let keeper = ContainerKeeper()
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func context() throws -> ModelContext {
        let c = try PersistenceController.makeInMemoryContainer()
        keeper.containers.append(c)
        return c.mainContext
    }

    private func owned(_ context: ModelContext, _ model: String = "Submariner") throws -> Watch {
        var d = WatchDraft(currency: "EUR"); d.brand = "Rolex"; d.model = model
        return try WatchEditor.create(from: d, in: context)
    }

    // MARK: Router against missing watches

    @Test func actionsOnAWatchThatNoLongerExistAreNotOffered() throws {
        let context = try context()
        let watch = try owned(context)
        let router = AppRouter(section: .timing)
        router.modelContext = context
        router.timingWatchID = watch.id
        router.selectedWatchIDs = [watch.id]
        #expect(router.canPerform(.startTimingSession) && router.canPerform(.logWear))

        try WatchEditor.delete([watch], in: context)                                    // deleted elsewhere (another window)
        #expect(!router.canPerform(.startTimingSession))
        #expect(!router.canPerform(.logWear) && !router.canPerform(.logWearOnDate))
        router.section = .myWatches
        #expect(!router.canPerform(.editWatch) && !router.canPerform(.recordValuation) && !router.canPerform(.addServiceRecord))
        router.perform(.startTimingSession)
        router.perform(.logWear)
        #expect(router.activeSheet == nil && router.errorMessage == nil)                // nothing happens, nothing breaks
    }

    // MARK: Timing state machine

    @Test func sessionStatusTransitionsAreOneWay() throws {
        let context = try context()
        let watch = try owned(context)
        let past = now.addingTimeInterval(-86_400 * 3)

        let a = try TimingService.startSession(for: watch, in: context, now: past)
        try TimingService.addMeasurement(to: a, referenceTimestamp: past, watchOffsetSeconds: 0, in: context, now: now)
        try TimingService.endSession(a, in: context, now: now)
        #expect(throws: TimingError.self) { try TimingService.endSession(a, in: context) }                 // end twice
        #expect(throws: TimingError.self) { try TimingService.cancelSession(a, in: context) }              // cancel after end
        #expect(throws: TimingError.self) { try TimingService.addMeasurement(to: a, referenceTimestamp: past, watchOffsetSeconds: 0, in: context, now: now) }

        let b = try TimingService.startSession(for: watch, in: context, now: past)                        // a new session after the old ended
        #expect(b !== a)
        try TimingService.cancelSession(b, in: context, now: now)
        #expect(throws: TimingError.self) { try TimingService.endSession(b, in: context) }                 // end after cancel
        #expect(throws: TimingError.self) { try TimingService.cancelSession(b, in: context) }
        let c = try TimingService.startSession(for: watch, in: context, now: past)                        // and another after a cancel
        #expect(c !== b && c.status == .active)
        #expect(watch.allTimingSessions.filter { $0.status == .active }.count == 1)
    }

    @Test func deletingAWatchWithAnActiveSessionAndPendingEverythingLeavesNoOrphans() async throws {
        let context = try context()
        let watch = try owned(context)
        let scheduler = FakeScheduler()
        let session = try TimingService.startSession(for: watch, in: context, now: now.addingTimeInterval(-3600))
        try TimingService.addMeasurement(to: session, referenceTimestamp: now.addingTimeInterval(-3600), watchOffsetSeconds: 1, in: context, now: now)
        _ = try await ReminderService.create(kind: .fullService, title: "", dueDate: now.addingTimeInterval(86_400 * 40), repeatMonths: 12, for: watch,
                                             in: context, scheduler: scheduler, preferences: ReminderPreferences(), now: now)
        var rec = ServiceRecordDraft(currency: "EUR"); rec.date = now.addingTimeInterval(-86_400)
        let record = try ServiceRecordEditor.save(rec, for: watch, in: context, now: now)
        let doc = WatchDocument(name: "Invoice", type: .serviceInvoice); context.insert(doc); doc.watch = watch; doc.serviceRecord = record
        try WearService.wear(watch, on: now.addingTimeInterval(-86_400), in: context, now: now)
        try MarketValueService.recordManual(value: 100, date: now.addingTimeInterval(-86_400), for: watch, in: context, now: now)
        try context.save()

        try WatchEditor.delete([watch], in: context)
        for type in [PricePoint.self as Any.Type] { _ = type }
        #expect(try context.fetchCount(FetchDescriptor<PricePoint>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<TimingSession>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<TimingMeasurement>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<ServiceRecord>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<ServiceTask>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<WatchDocument>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<WearLog>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<PurchaseRecord>()) == 0)
    }

    @Test func deletingAServiceRecordKeepsItsDocumentAndOtherRecords() throws {
        let context = try context()
        let watch = try owned(context)
        var d = ServiceRecordDraft(currency: "EUR"); d.date = now.addingTimeInterval(-86_400 * 5)
        let r1 = try ServiceRecordEditor.save(d, for: watch, in: context, now: now)
        d.date = now.addingTimeInterval(-86_400 * 2)
        let r2 = try ServiceRecordEditor.save(d, for: watch, in: context, now: now)
        let doc = WatchDocument(name: "Report", type: .serviceReport); context.insert(doc); doc.watch = watch; doc.serviceRecord = r1
        try ServiceRecordEditor.delete(r1, in: context)
        #expect(watch.allServiceRecords.count == 1 && watch.allServiceRecords.first === r2)
        #expect(watch.allDocuments.count == 1 && watch.allDocuments.first?.serviceRecord == nil)
    }

    // MARK: Full ownership lifecycle

    @Test func aDreamBecomesOwnedIsArchivedRestoredAndDeletedWithoutInconsistency() throws {
        let context = try context()
        var dream = DreamWatchDraft(currency: "EUR"); dream.brand = "Vacheron"; dream.model = "Overseas"; dream.estimatedValue = 21_000; dream.targetPrice = 19_000
        let watch = try DreamWatchEditor.create(dream, in: context, now: now.addingTimeInterval(-86_400 * 30))
        #expect(watch.ownershipStatus == .dream && watch.dreamMetadata != nil)

        try DreamWatchEditor.markAsAcquired(watch, in: context, now: now)
        var purchase = WatchDraft(watch: watch)
        purchase.hasPurchaseDate = true; purchase.purchaseDate = now.addingTimeInterval(-86_400); purchase.purchasePrice = 19_500
        try WatchEditor.update(watch, from: purchase, in: context, now: now)
        #expect(watch.ownershipStatus == .owned && watch.dreamMetadata == nil)
        #expect(watch.allPricePoints.contains { $0.source == .purchase && $0.value == 19_500 })
        #expect(watch.gainLoss == 1_500)                                                // 21,000 now vs 19,500 paid
        #expect(PortfolioCalculator.summary(for: [watch], currency: "EUR").watchCount == 1)

        try WatchEditor.setArchived(true, for: [watch], in: context, now: now)
        #expect(PortfolioCalculator.summary(for: [watch], currency: "EUR").watchCount == 0)
        #expect(!GlobalSearch.results(in: [watch], query: "Overseas").isEmpty)           // archived watches stay searchable
        try WatchEditor.setArchived(false, for: [watch], in: context, now: now)
        try WatchEditor.delete([watch], in: context)
        #expect(try context.fetchCount(FetchDescriptor<DreamWatchMetadata>()) == 0)
    }

    @Test func promotingAWatchWhoseMetadataVanishedStillWorks() throws {
        let context = try context()
        var dream = DreamWatchDraft(currency: "EUR"); dream.brand = "A"; dream.model = "B"
        let watch = try DreamWatchEditor.create(dream, in: context)
        if let meta = watch.dreamMetadata { context.delete(meta); try context.save() }
        #expect(watch.dreamTargetStatus == .noTarget && watch.dreamChangeSinceAdded == nil && watch.dreamDistanceSort == .infinity)
        let edit = DreamWatchDraft(watch: watch)
        #expect(throws: Never.self) { try DreamWatchEditor.update(watch, from: edit, in: context) }      // recreates the metadata
        #expect(watch.dreamMetadata != nil)
        #expect(throws: Never.self) { try DreamWatchEditor.markAsAcquired(watch, in: context) }
    }

    // MARK: Concurrency and rapid actions

    @Test func rapidTogglesAndParallelSyncsStayConsistent() async throws {
        let context = try context()
        let watch = try owned(context)
        for _ in 0..<9 { try WearService.toggleToday(watch, in: context, now: now) }                  // nine clicks: net worn
        #expect(WearService.isWorn(watch, on: now) && watch.allWearLogs.count == 1)
        for _ in 0..<2 { try WearService.toggleToday(watch, in: context, now: now) }
        #expect(watch.allWearLogs.count == 1)

        let scheduler = FakeScheduler()
        for i in 0..<5 {
            _ = try await ReminderService.create(kind: .custom, title: "R\(i)", dueDate: now.addingTimeInterval(Double(40 + i) * 86_400), repeatMonths: nil,
                                                 for: watch, in: context, scheduler: scheduler, preferences: ReminderPreferences(), now: now)
        }
        let first = Task { @MainActor in await ReminderService.syncAll(in: context, scheduler: scheduler, preferences: ReminderPreferences(), now: now) }
        let second = Task { @MainActor in await ReminderService.syncAll(in: context, scheduler: scheduler, preferences: ReminderPreferences(), now: now) }
        await first.value
        await second.value
        #expect(await scheduler.pendingIdentifiers().count == 5)                                       // no duplicates, nothing lost
    }

    // MARK: Time zones and DST

    @Test func reminderFireDatesSurviveDaylightSavingChanges() throws {
        var ny = Calendar(identifier: .gregorian); ny.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let nowNY = ny.date(from: DateComponents(year: 2027, month: 3, day: 1, hour: 12)) ?? now
        // Due the day DST starts (2027-03-14), 7 days' notice → 9:00 on 3 Mar; and 14 days → 28 Feb.
        let due = ny.date(from: DateComponents(year: 2027, month: 3, day: 14)) ?? now
        let fire = try #require(ReminderService.fireDate(dueDate: due, leadDays: 7, now: nowNY, calendar: ny))
        let parts = ny.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        #expect(parts.month == 3 && parts.day == 7 && parts.hour == 9 && parts.minute == 0)
        // Fire date landing on the 'missing hour' of the spring change is still a real instant at 9:00 local.
        let nextDay = ny.date(from: DateComponents(year: 2027, month: 3, day: 14, hour: 9))
        let across = try #require(ReminderService.fireDate(dueDate: due, leadDays: 0, now: nowNY, calendar: ny))
        #expect(across == nextDay)
        // Autumn change (2027-11-07) with a monthly repeat.
        let completed = ny.date(from: DateComponents(year: 2027, month: 10, day: 7, hour: 20)) ?? now
        #expect(ny.date(byAdding: .month, value: 1, to: completed) != nil)
    }

    @Test func wearDaysFollowTheLocalCalendarNearMidnightInAnyTimeZone() throws {
        let context = try context()
        let watch = try owned(context)
        for zone in ["Pacific/Kiritimati", "Pacific/Pago_Pago", "Asia/Kolkata", "Europe/Madrid"] {
            var cal = Calendar(identifier: .gregorian); cal.timeZone = try #require(TimeZone(identifier: zone))
            let lateEvening = cal.date(from: DateComponents(year: 2027, month: 5, day: 10, hour: 23, minute: 59, second: 30)) ?? now
            let justAfter = cal.date(from: DateComponents(year: 2027, month: 5, day: 11, hour: 0, minute: 0, second: 30)) ?? now
            let clock = justAfter.addingTimeInterval(3600)
            let a = try WearService.wear(watch, on: lateEvening, in: context, now: clock, calendar: cal)
            let b = try WearService.wear(watch, on: justAfter, in: context, now: clock, calendar: cal)
            #expect(a !== b, "\(zone): 23:59 and 00:00 are different days")
            #expect(cal.component(.day, from: a.date) == 10 && cal.component(.hour, from: a.date) == 0)
            #expect(cal.component(.day, from: b.date) == 11)
            for log in watch.allWearLogs { context.delete(log) }
            try context.save()
        }
    }

    // MARK: Boundaries of statistics

    @Test func wearPeriodBoundariesAreInclusiveAndFutureEntriesAreIgnored() throws {
        let context = try context()
        let cal = Calendar(identifier: .gregorian)
        let today = cal.date(from: DateComponents(year: 2027, month: 6, day: 15, hour: 12)) ?? now
        let watch = try owned(context)
        watch.purchaseDate = cal.date(from: DateComponents(year: 2025, month: 1, day: 1))
        for date in [cal.date(from: DateComponents(year: 2026, month: 12, day: 31)), cal.date(from: DateComponents(year: 2027, month: 1, day: 1)),
                     cal.date(from: DateComponents(year: 2026, month: 6, day: 15)), cal.date(from: DateComponents(year: 2026, month: 6, day: 14)), today] {
            let log = WearLog(date: cal.startOfDay(for: date ?? today)); context.insert(log); log.watch = watch
        }
        let future = WearLog(date: cal.date(byAdding: .day, value: 3, to: today) ?? today); context.insert(future); future.watch = watch   // clock skew / bad import
        try context.save()

        func days(_ p: InsightsPeriod) -> Int { WearStatistics.overview(for: [watch], period: p, now: today, calendar: cal).summaries.first?.days ?? -1 }
        #expect(days(.thisYear) == 2)            // 1 Jan 2027 and today (31 Dec 2026 is last year)
        #expect(days(.last12Months) == 4)        // 15 Jun 2026 is the first included day; 14 Jun is out
        #expect(days(.allTime) == 5)             // the future entry never counts
        let frequency = WearStatistics.recentFrequency(watch, window: 1, now: today, calendar: cal)
        #expect(frequency.worn == 1 && frequency.of == 1)
    }

    @Test func portfolioHistoryHandlesStrangeTimelines() {
        func valuation(entered: Int, left: Int? = nil, _ points: [(Int, Double)]) -> WatchValuation {
            let base = Date(timeIntervalSince1970: 1_800_000_000)
            return WatchValuation(id: UUID(), currency: "EUR", entered: base.addingTimeInterval(Double(entered) * 86_400),
                                  left: left.map { base.addingTimeInterval(Double($0) * 86_400) }, cost: 100,
                                  points: points.map { ValuePoint(date: base.addingTimeInterval(Double($0.0) * 86_400), value: $0.1) })
        }
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        // Bought in the future, archived before it was bought, and a watch with a single point: none may crash or invent value.
        let future = valuation(entered: 10, [(10, 500)])
        let backwards = valuation(entered: -5, left: -20, [(-5, 700)])
        let single = valuation(entered: -30, [(-30, 300)])
        for range in HistoryRange.allCases {
            let series = PortfolioHistory.series([future, backwards, single], range: range, now: now)
            #expect(series.points.allSatisfy { $0.value.isFinite && $0.value >= 0 })
            #expect(series.points.allSatisfy { $0.value <= 300 + 1e-9 }, "\(range)")           // only the single watch is ever present
        }
        #expect(PortfolioHistory.series([future], range: .all, now: now).points.isEmpty)
        #expect(PortfolioHistory.series([valuation(entered: 0, [(0, 10)])], range: .all, now: now).points.count == 1)   // entered "now"
    }

    @Test func downsamplingNeverExceedsTinyLimits() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let points = (0..<100).map { ValuePoint(date: start.addingTimeInterval(Double($0) * 60), value: Double($0)) }
        #expect(ValueHistory.downsample(points, maxCount: 0).isEmpty)
        #expect(ValueHistory.downsample(points, maxCount: 1).count == 1)
        #expect(ValueHistory.downsample(points, maxCount: 2) == [points.first, points.last].compactMap { $0 })
        #expect(ValueHistory.downsample(points, maxCount: 3).count <= 3)
        #expect(ValueHistory.downsample([], maxCount: 10).isEmpty)
        #expect(ValueHistory.clip([], to: .oneYear, now: start).isEmpty)
    }

    // MARK: Formats

    @Test func formattersNeverTrapOnNonFiniteInput() {
        #expect(ElapsedFormatter.string(seconds: .nan) == "—")
        #expect(ElapsedFormatter.string(seconds: .infinity) == "—")
        #expect(ElapsedFormatter.string(seconds: -5) == "0 min")
        #expect(TimingRateFormatter.string(secondsPerDay: .nan) == "—")
        #expect(TimingRateFormatter.string(secondsPerDay: .infinity) == "—")
        #expect(PercentageFormatter.signedString(fromFraction: .nan) == "—")
        #expect(ElapsedFormatter.string(seconds: 1e15) != "")
    }

    @Test func formattersWorkInOtherRegions() {
        for id in ["de_DE", "fr_FR", "es_ES", "ar_SA", "ja_JP", "hi_IN", "pt_BR"] {
            let locale = Locale(identifier: id)
            #expect(!MoneyFormatter(currencyCode: "EUR", locale: locale).string(from: 14_650).isEmpty, "\(id)")
            #expect(MoneyFormatter(currencyCode: "JPY", locale: locale).signedString(from: -1_200).count > 1, "\(id)")
            #expect(!TimingRateFormatter.string(secondsPerDay: 1.72, locale: locale).isEmpty, "\(id)")
            #expect(TimingRateFormatter.string(secondsPerDay: 0.04, locale: locale).hasSuffix("s/day"), "\(id)")
            #expect(!PercentageFormatter.signedString(fromFraction: 0.074, locale: locale).isEmpty, "\(id)")
        }
        // Reports are locale-proof even when the Mac is set to a comma-decimal region.
        #expect(CSV.number(1234.567, digits: 1) == "1234.6")
        #expect(CSV.decimal(Decimal(string: "1234.5")) == "1234.5")
    }

    @Test func searchSurvivesHostileQueries() throws {
        let context = try context()
        let watch = try owned(context)
        let queries = [".*", "[", "(", "\\", "%", "\0", String(repeating: "a", count: 5_000), "🧨", "   ", "\n", "' OR 1=1 --", "<script>"]
        for q in queries { _ = GlobalSearch.results(in: [watch], query: q) }
        let router = AppRouter(section: .overview)
        let all = QuickActionCatalog.actions(router: router, watches: [watch]) {}
        for q in queries { _ = QuickActionCatalog.filter(all, query: q) }
        #expect(GlobalSearch.results(in: [watch], query: "rolex").watches.count == 1)
        #expect(AppSection(rawValue: "bogus") == nil && CollectionViewMode(rawValue: "x") == nil && AppearancePreference(rawValue: "x") == nil)
    }
}
