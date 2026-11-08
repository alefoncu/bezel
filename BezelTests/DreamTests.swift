import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct DreamTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func draft(value: Decimal? = 21_400, target: Decimal? = 19_500) -> DreamWatchDraft {
        var d = DreamWatchDraft(currency: "EUR")
        d.brand = "Vacheron Constantin"; d.model = "Overseas Dual Time"; d.reference = "7900V"
        d.estimatedValue = value; d.targetPrice = target
        return d
    }

    /// A valuation recorded after the watch was added, as in real use.
    private func record(_ value: Decimal, on watch: Watch, in context: ModelContext, hours: Double = 1) throws {
        let date = now.addingTimeInterval(hours * 3600)
        try MarketValueService.recordManual(value: value, date: date, for: watch, in: context, now: date)
    }

    private func money(_ value: Decimal) -> String { MoneyFormatter(currencyCode: "EUR").string(from: value) }

    // MARK: Create / update

    @Test func creatingADreamKeepsItOutOfTheCollection() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        var d = draft(); d.priority = .high; d.notes = "Blue dial"
        let watch = try DreamWatchEditor.create(d, in: context, now: now)

        #expect(watch.ownershipStatus == .dream)
        #expect(watch.currentEstimatedValue == 21_400 && watch.valuationCurrency == "EUR")
        let meta = try #require(watch.dreamMetadata)
        #expect(meta.valueWhenAdded == 21_400 && meta.targetPrice == 19_500 && meta.priority == .high && meta.dateAdded == now)
        #expect(watch.allPricePoints.count == 1 && watch.allPricePoints.first?.value == 21_400)
        #expect(watch.purchasePrice == nil && watch.allServiceRecords.isEmpty)

        let summary = PortfolioCalculator.summary(for: [watch], currency: "EUR")
        #expect(summary.watchCount == 0 && summary.currentValue == 0)           // dreams never count toward the portfolio
        #expect(PortfolioHistory.snapshots(from: [watch], currency: "EUR").items.isEmpty)
    }

    @Test func validationAndOptionalValues() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        #expect(throws: DreamWatchError.self) { try DreamWatchEditor.create(self.draft(value: 0), in: context) }
        #expect(throws: DreamWatchError.self) { try DreamWatchEditor.create(self.draft(target: -5), in: context) }
        #expect(try context.fetchCount(FetchDescriptor<Watch>()) == 0)

        var bare = DreamWatchDraft(currency: "EUR")
        #expect(!bare.isValid)
        bare.brand = "Grand Seiko"; bare.model = "Snowflake"
        #expect(bare.isValid)
        let watch = try DreamWatchEditor.create(bare, in: context)
        #expect(watch.currentEstimatedValue == nil && watch.allPricePoints.isEmpty && watch.dreamTargetStatus == .noTarget)
    }

    @Test func updatingRecordsNewValuesAndReturnsThePreviousOne() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try DreamWatchEditor.create(draft(), in: context, now: now)

        var edit = DreamWatchDraft(watch: watch)
        #expect(edit.estimatedValue == 21_400 && edit.targetPrice == 19_500)
        edit.estimatedValue = 19_400; edit.priority = .low; edit.alertWhenBelowTarget = true; edit.materialChangePercent = 8
        let previous = try DreamWatchEditor.update(watch, from: edit, in: context, now: now.addingTimeInterval(86_400))
        #expect(previous == 21_400)
        #expect(watch.currentEstimatedValue == 19_400 && watch.allPricePoints.count == 2)
        let meta = try #require(watch.dreamMetadata)
        #expect(meta.valueWhenAdded == 21_400)                                    // the baseline never moves
        #expect(meta.priority == .low && meta.alertWhenBelowTarget && abs(meta.materialChangeThreshold - 0.08) < 1e-9)

        // Unchanged value: no new history entry.
        _ = try DreamWatchEditor.update(watch, from: edit, in: context, now: now.addingTimeInterval(2 * 86_400))
        #expect(watch.allPricePoints.count == 2)

        // A dream added without a value gets its baseline from the first value entered.
        var empty = DreamWatchDraft(currency: "EUR"); empty.brand = "A"; empty.model = "B"
        let later = try DreamWatchEditor.create(empty, in: context)
        var withValue = DreamWatchDraft(watch: later); withValue.estimatedValue = 5_000
        _ = try DreamWatchEditor.update(later, from: withValue, in: context)
        #expect(later.dreamMetadata?.valueWhenAdded == 5_000)
    }

    @Test func acquiringMovesADreamIntoTheCollectionAndKeepsItsHistory() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try DreamWatchEditor.create(draft(), in: context, now: now)
        let pointCount = watch.allPricePoints.count

        try DreamWatchEditor.markAsAcquired(watch, in: context, now: now)
        #expect(watch.ownershipStatus == .owned && watch.dreamMetadata == nil)
        #expect(try context.fetchCount(FetchDescriptor<DreamWatchMetadata>()) == 0)
        #expect(watch.allPricePoints.count == pointCount && watch.currentEstimatedValue == 21_400)
        #expect(PortfolioCalculator.summary(for: [watch], currency: "EUR").watchCount == 1)

        try DreamWatchEditor.markAsAcquired(watch, in: context, now: now)         // already owned: nothing happens
        #expect(watch.ownershipStatus == .owned)
    }

    // MARK: Metrics

    @Test func targetMathMatchesTheSpecExample() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        var d = draft(value: 23_530)
        let watch = try DreamWatchEditor.create(d, in: context, now: now)
        d = DreamWatchDraft(watch: watch); d.estimatedValue = 21_400
        _ = try DreamWatchEditor.update(watch, from: d, in: context, now: now.addingTimeInterval(86_400))

        #expect(watch.dreamChangeSinceAdded == -2_130)
        #expect(abs((watch.dreamChangeFraction ?? 0) - (-2_130.0 / 23_530.0)) < 1e-9)
        guard case .above(let amount, let fraction) = watch.dreamTargetStatus else { Issue.record("expected above target"); return }
        #expect(amount == 1_900)
        #expect(abs(fraction - 0.0888) < 0.0005)                                  // 1,900 / 21,400 = 8.9%
        #expect(watch.dreamTargetStatus.summary(currencyCode: "EUR").contains(money(1_900)))
        #expect(watch.dreamTargetStatus.summary(currencyCode: "EUR").contains(0.0888.formatted(.percent.precision(.fractionLength(1)))))
    }

    @Test func targetStatesAndSorting() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        func make(_ name: String, value: Decimal?, target: Decimal?) throws -> Watch {
            var d = DreamWatchDraft(currency: "EUR"); d.brand = "X"; d.model = name; d.estimatedValue = value; d.targetPrice = target
            return try DreamWatchEditor.create(d, in: context, now: now)
        }
        let reached = try make("Reached", value: 9_000, target: 10_000)
        let exact = try make("Exact", value: 10_000, target: 10_000)
        let near = try make("Near", value: 10_300, target: 10_000)
        let far = try make("Far", value: 20_000, target: 10_000)
        let noTarget = try make("NoTarget", value: 5_000, target: nil)
        let noValue = try make("NoValue", value: nil, target: 5_000)

        #expect(reached.dreamTargetStatus == .reached(margin: 1_000))
        #expect(exact.dreamTargetStatus == .reached(margin: 0))
        #expect(exact.dreamTargetStatus.summary(currencyCode: "EUR") == "Target reached")
        #expect(noTarget.dreamTargetStatus == .noTarget && noValue.dreamTargetStatus == .noValue)
        #expect(reached.dreamTargetStatus.isReached && !near.dreamTargetStatus.isReached)

        let sorted = [far, noTarget, near, reached, noValue].sorted { $0.dreamDistanceSort < $1.dreamDistanceSort }
        #expect(sorted.first === reached && sorted[1] === near && sorted[2] === far)
        #expect(Set([sorted[3].model, sorted[4].model]) == ["NoTarget", "NoValue"])   // unknown goes last
    }

    // MARK: Attention

    @Test func attentionFlagsDreamsAtOrNearTarget() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        func make(_ name: String, value: Decimal, target: Decimal) throws -> Watch {
            var d = DreamWatchDraft(currency: "EUR"); d.brand = "X"; d.model = name; d.estimatedValue = value; d.targetPrice = target
            return try DreamWatchEditor.create(d, in: context, now: now)
        }
        let reached = try make("Reached", value: 9_000, target: 10_000)
        let near = try make("Near", value: 10_400, target: 10_000)       // 3.8% above
        let far = try make("Far", value: 12_000, target: 10_000)

        let items = AttentionService.items(for: [reached, near, far], now: now).filter { $0.kind == .dreamTarget }
        #expect(Set(items.map(\.watchID)) == [reached.id, near.id])
        #expect(items.contains { $0.message.contains("reached your target") })
        #expect(items.contains { $0.message.contains("within 5%") })
    }

    // MARK: Alerts

    private func alertWatch(_ context: ModelContext, below: Bool = true, change: Bool = false, threshold: Double = 5, value: Decimal = 21_400) throws -> Watch {
        var d = draft(value: value); d.alertWhenBelowTarget = below; d.alertOnMaterialChange = change; d.materialChangePercent = threshold
        return try DreamWatchEditor.create(d, in: context, now: now)
    }

    @Test func targetAlertFiresOnlyWhenCrossingIntoTheTarget() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try alertWatch(context)
        try record(19_400, on: watch, in: context)

        let crossing = PriceAlertService.alerts(for: watch, previous: 21_400)
        #expect(crossing.map(\.kind) == [.reachedTarget])
        #expect(crossing.first?.message.contains("at or below your target") == true)
        #expect(PriceAlertService.alerts(for: watch, previous: 19_450).isEmpty)       // already below: no repeat
        #expect(PriceAlertService.alerts(for: watch, previous: 19_400).isEmpty)       // unchanged
        #expect(PriceAlertService.alerts(for: watch, previous: nil).isEmpty)          // no baseline
        let exact = try alertWatch(context, value: 20_000)
        try record(19_500, on: exact, in: context)
        #expect(PriceAlertService.alerts(for: exact, previous: 20_000).map(\.kind) == [.reachedTarget])   // equal to target counts
    }

    @Test func materialChangeNeedsTheThresholdAndTheSwitch() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try alertWatch(context, below: false, change: true, threshold: 5)
        try record(20_500, on: watch, in: context)        // -4.2%
        #expect(PriceAlertService.alerts(for: watch, previous: 21_400).isEmpty)
        try record(19_900, on: watch, in: context, hours: 2)
        let alerts = PriceAlertService.alerts(for: watch, previous: 21_400)                                           // -7.0%
        #expect(alerts.map(\.kind) == [.materialChange])
        #expect(alerts.first?.message.contains(PercentageFormatter.signedString(fromFraction: (19_900.0 - 21_400.0) / 21_400.0)) == true)

        watch.dreamMetadata?.alertOnMaterialChange = false
        #expect(PriceAlertService.alerts(for: watch, previous: 21_400).isEmpty)
        let both = try alertWatch(context, below: true, change: true, threshold: 5)
        try record(18_000, on: both, in: context)
        #expect(Set(PriceAlertService.alerts(for: both, previous: 21_400).map(\.kind)) == [.reachedTarget, .materialChange])
    }

    @Test func ownedWatchesNeverRaisePriceAlerts() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try alertWatch(context)
        try DreamWatchEditor.markAsAcquired(watch, in: context, now: now)
        try record(10_000, on: watch, in: context)
        #expect(PriceAlertService.alerts(for: watch, previous: 21_400).isEmpty)
    }

    @Test func evaluateSchedulesNotificationsOnlyWhenEnabledAndAuthorised() async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try alertWatch(context)
        try record(19_000, on: watch, in: context)

        let scheduler = FakeScheduler()
        let alerts = await PriceAlertService.evaluate(watch, previous: 21_400, scheduler: scheduler, enabled: true, now: now)
        #expect(alerts.count == 1)
        let pending = await scheduler.pendingIdentifiers()
        #expect(pending.count == 1 && pending.first?.hasPrefix(PriceAlertService.identifierPrefix) == true)
        #expect(await scheduler.scheduled[pending.first ?? ""]?.fireDate == now.addingTimeInterval(2))
        #expect(await scheduler.scheduled[pending.first ?? ""]?.title == "Price alert")

        let off = FakeScheduler()
        #expect(await PriceAlertService.evaluate(watch, previous: 21_400, scheduler: off, enabled: false, now: now).isEmpty)
        #expect(await off.pendingIdentifiers().isEmpty)

        let denied = FakeScheduler(state: .denied)
        #expect(await PriceAlertService.evaluate(watch, previous: 21_400, scheduler: denied, enabled: true, now: now).count == 1)   // still computed
        let deniedPending = await denied.pendingIdentifiers()
        let deniedPrompts = await denied.promptCount
        #expect(deniedPending.isEmpty && deniedPrompts == 0)                                      // but nothing sent, no prompt

        // Reminder sync must not touch price alerts.
        await ReminderService.syncAll(in: context, scheduler: scheduler, preferences: ReminderPreferences(), now: now)
        #expect(await scheduler.pendingIdentifiers().count == 1)
    }

    // MARK: Router and sample data

    @Test func routerAddsAcquiresAndRevealsDreams() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try DreamWatchEditor.create(draft(), in: context, now: now)
        let router = AppRouter(section: .dreamCollection)
        router.modelContext = context

        #expect(router.canPerform(.addDreamWatch))
        router.perform(.addDreamWatch)
        #expect(router.activeSheet == .addDream)

        router.section = .overview
        router.reveal(watch)
        #expect(router.section == .dreamCollection && router.selectedWatchID == watch.id)

        router.pendingAcquisition = watch.id
        router.confirmAcquisition()
        #expect(router.pendingAcquisition == nil && watch.ownershipStatus == .owned)
        #expect(router.section == .myWatches && router.activeSheet == .editWatch(watch.id))   // straight on to the purchase details
        #expect(AppAction.addMenuActions(for: .dreamCollection) == [.addDreamWatch])
    }

    @Test func sampleDreamWatchesMatchTheSpecExample() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext)
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let overseas = try #require(watches.first { $0.reference.hasPrefix("7900V") })
        #expect(overseas.ownershipStatus == .dream)
        #expect(overseas.currentEstimatedValue == 21_400)
        #expect(overseas.dreamChangeSinceAdded == -2_130)
        guard case .above(let amount, _) = overseas.dreamTargetStatus else { Issue.record("expected above target"); return }
        #expect(amount == 1_900)
        #expect(overseas.allPricePoints.count > 3)
    }
}
