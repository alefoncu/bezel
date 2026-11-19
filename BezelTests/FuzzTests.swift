import Foundation
import SwiftData
import Testing
@testable import Bezel

/// Applies long random sequences of real operations (through the same services the UI uses) and checks the
/// collection's invariants after every step. Failures print the seed and the operation trail to reproduce them.
@MainActor
struct FuzzTests {
    private let keeper = ContainerKeeper()

    private struct Runner {
        var rng: SeededGenerator
        let context: ModelContext
        let scheduler = FakeScheduler()
        let clock = Date(timeIntervalSince1970: 1_800_000_000)
        var trail: [String] = []

        mutating func pick<T>(_ items: [T]) -> T? { items.isEmpty ? nil : items[Int.random(in: 0..<items.count, using: &rng)] }
        mutating func chance(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &rng) < p }
        mutating func days(_ range: ClosedRange<Int>) -> Date { clock.addingTimeInterval(Double(Int.random(in: range, using: &rng)) * 86_400) }
        mutating func money() -> Decimal { Decimal(Int.random(in: 1...90_000, using: &rng)) }
        mutating func maybeMoney() -> Decimal? { chance(0.25) ? nil : money() }

        func watches() -> [Watch] { (try? context.fetch(FetchDescriptor<Watch>())) ?? [] }
    }

    private func step(_ r: inout Runner, _ i: Int) async throws {
        let all = r.watches()
        let owned = all.filter { $0.ownershipStatus == .owned }
        let op = Int.random(in: 0..<20, using: &r.rng)
        func log(_ s: String) { r.trail.append("#\(i) \(s)") }

        switch op {
        case 0, 1:
            var d = WatchDraft(currency: r.chance(0.2) ? "USD" : "EUR")
            d.brand = "B\(Int.random(in: 0..<6, using: &r.rng))"; d.model = "M\(i)"
            d.purchasePrice = r.maybeMoney(); d.currentEstimatedValue = r.maybeMoney()
            if r.chance(0.7) { d.hasPurchaseDate = true; d.purchaseDate = r.days(-900 ... -1) }
            log("create owned price=\(String(describing: d.purchasePrice)) value=\(String(describing: d.currentEstimatedValue)) \(d.currency)")
            _ = try? WatchEditor.create(from: d, in: r.context, now: r.clock)
        case 2:
            var d = DreamWatchDraft(currency: "EUR"); d.brand = "D"; d.model = "W\(i)"
            d.estimatedValue = r.maybeMoney(); d.targetPrice = r.maybeMoney(); d.alertOnMaterialChange = r.chance(0.5)
            log("create dream")
            _ = try? DreamWatchEditor.create(d, in: r.context, now: r.clock)
        case 3:
            guard let w = r.pick(owned) else { return }
            var d = WatchDraft(watch: w)
            if r.chance(0.5) { d.currentEstimatedValue = r.maybeMoney() }
            if r.chance(0.3) { d.currency = d.currency == "EUR" ? "USD" : "EUR" }
            if r.chance(0.3) { d.purchasePrice = r.maybeMoney() }
            if r.chance(0.2) { d.purchasePrice = -1 }                     // invalid on purpose
            log("edit owned \(w.model) -> value=\(String(describing: d.currentEstimatedValue)) \(d.currency) price=\(String(describing: d.purchasePrice))")
            _ = try? WatchEditor.update(w, from: d, in: r.context, now: r.clock)
        case 4:
            guard let w = r.pick(all.filter { $0.ownershipStatus == .dream }) else { return }
            var d = DreamWatchDraft(watch: w)
            d.estimatedValue = r.maybeMoney(); d.targetPrice = r.maybeMoney()
            if r.chance(0.2) { d.currency = "JPY" }
            log("edit dream \(w.model)")
            _ = try? DreamWatchEditor.update(w, from: d, in: r.context, now: r.clock)
        case 5, 6:
            guard let w = r.pick(all.filter { $0.ownershipStatus != .sold }) else { return }
            let date = r.days(-400 ... 0)
            log("valuation \(w.model)")
            _ = try? MarketValueService.recordManual(value: r.money(), date: date, for: w, in: r.context, now: r.clock)
        case 7:
            guard let w = r.pick(all), let p = r.pick(w.allPricePoints) else { return }
            log("delete valuation \(w.model)")
            try? MarketValueService.deleteEstimate(p, in: r.context, now: r.clock)
        case 8:
            guard let w = r.pick(all) else { return }
            let archive = r.chance(0.5)
            log("\(archive ? "archive" : "restore") \(w.model)")
            try WatchEditor.setArchived(archive, for: [w], in: r.context, now: r.clock)
        case 9:
            guard let w = r.pick(all), r.chance(0.5) else { return }
            log("delete \(w.model)")
            let ids = ReminderService.notificationIdentifiers(for: [w])
            try WatchEditor.delete([w], in: r.context)
            await r.scheduler.cancel(identifiers: ids)
        case 10:
            guard let w = r.pick(owned) else { return }
            log("wear \(w.model)")
            let date = r.days(-60 ... 0)
            try WearService.wear(w, on: date, in: r.context, now: r.clock)
        case 11:
            guard let w = r.pick(owned) else { return }
            log("toggle wear \(w.model)")
            try WearService.toggleToday(w, in: r.context, now: r.clock)
        case 12:
            guard let w = r.pick(owned) else { return }
            let session = try TimingService.startSession(for: w, in: r.context, now: r.clock)
            let count = Int.random(in: 1...4, using: &r.rng)
            for _ in 0..<count {
                let t = r.clock.addingTimeInterval(-Double(Int.random(in: 1...200, using: &r.rng)) * 3600)
                _ = try? TimingService.addMeasurement(to: session, referenceTimestamp: t, watchOffsetSeconds: Double.random(in: -20...20, using: &r.rng),
                                                      position: r.pick(TimingPosition.allCases) ?? .unknown, in: r.context, now: r.clock)
            }
            log("timing \(w.model) x\(count)")
        case 13:
            guard let w = r.pick(owned), let s = r.pick(w.allTimingSessions.filter { $0.status == .active }) else { return }
            let end = r.chance(0.5)
            log("\(end ? "end" : "cancel") session \(w.model)")
            if end { try? TimingService.endSession(s, in: r.context, now: r.clock) } else { try TimingService.cancelSession(s, in: r.context, now: r.clock) }
        case 14:
            guard let w = r.pick(owned), let s = r.pick(w.allTimingSessions), let m = r.pick(s.allMeasurements) else { return }
            log("delete measurement \(w.model)")
            try TimingService.deleteMeasurement(m, in: r.context)
        case 15:
            guard let w = r.pick(owned) else { return }
            let kind = r.pick(ServiceTaskKind.allCases) ?? .custom
            log("reminder \(w.model)")
            _ = try await ReminderService.create(kind: kind, title: r.chance(0.5) ? "" : "T\(i)", dueDate: r.chance(0.1) ? nil : r.days(-30 ... 400),
                                                 repeatMonths: r.chance(0.5) ? 12 : nil, for: w, in: r.context, scheduler: r.scheduler,
                                                 preferences: ReminderPreferences(), now: r.clock)
        case 16:
            guard let w = r.pick(owned), let t = r.pick(w.allServiceTasks.filter { !$0.isCompleted }) else { return }
            let complete = r.chance(0.6)
            log("\(complete ? "complete" : "delete") reminder \(w.model)")
            if complete { _ = try await ReminderService.complete(t, on: r.days(-5 ... 0), in: r.context, scheduler: r.scheduler, preferences: ReminderPreferences(), now: r.clock) }
            else { try await ReminderService.delete(t, in: r.context, scheduler: r.scheduler) }
        case 17:
            guard let w = r.pick(owned) else { return }
            var d = ServiceRecordDraft(currency: "EUR"); d.date = r.days(-300 ... 0); d.serviceType = r.pick(ServiceType.allCases) ?? .other
            d.waterResistanceTested = r.chance(0.4); d.cost = r.chance(0.5) ? r.money() : nil
            log("service record \(w.model)")
            let record = try ServiceRecordEditor.save(d, for: w, in: r.context, now: r.clock)
            if r.chance(0.3) { try ServiceRecordEditor.delete(record, in: r.context) }
        case 18:
            guard let w = r.pick(all.filter { $0.ownershipStatus == .dream }) else { return }
            log("acquire \(w.model)")
            try DreamWatchEditor.markAsAcquired(w, in: r.context, now: r.clock)
        default:
            guard let w = r.pick(all.filter { $0.ownershipStatus != .sold }) else { return }
            let bad = r.chance(0.3)
            let quote = MarketQuote(value: bad ? -5 : r.money(), currency: r.chance(0.2) ? "JPY" : w.valuationCurrency,
                                    date: r.days(-100 ... (bad ? 30 : 0)), source: .provider, sourceDescription: "Fuzz", confidence: .low)
            log("quote \(w.model) bad=\(bad)")
            _ = try? MarketValueService.apply(quote, to: w, in: r.context, now: r.clock)
        }
    }

    /// Everything that must be true of the data no matter what the user did.
    private func invariants(_ r: Runner, deep: Bool = true) throws -> [String] {
        var problems: [String] = []
        let watches = r.watches()
        let calendar = Calendar.current
        for w in watches {
            let tag = "\(w.ownershipStatus.rawValue) \(w.model)"
            if let v = w.currentEstimatedValue, v <= 0 { problems.append("\(tag): non-positive cached value \(v)") }
            if let p = w.purchasePrice, p < 0 { problems.append("\(tag): negative purchase price") }
            if w.ownershipStatus == .dream, w.dreamMetadata == nil { problems.append("\(tag): dream without metadata") }
            if w.ownershipStatus != .dream, w.dreamMetadata != nil { problems.append("\(tag): non-dream with dream metadata") }
            if w.ownershipStatus == .archived, w.archivedAt == nil { problems.append("\(tag): archived without date") }
            if w.ownershipStatus == .owned, w.archivedAt != nil { problems.append("\(tag): owned with archive date") }
            if w.allTimingSessions.filter({ $0.status == .active }).count > 1 { problems.append("\(tag): several active sessions") }
            if w.ownershipStatus == .dream, !w.allWearLogs.isEmpty { problems.append("\(tag): a dream was worn") }

            // The cached current value must be what the valuation policy derives from the history.
            let estimates = w.allPricePoints.filter { $0.source != .purchase && $0.currency == w.valuationCurrency }
            let manual = estimates.filter(\.isManual)
            let pool = manual.isEmpty ? estimates : manual
            let expected = pool.max { ($0.date, $0.createdAt) < ($1.date, $1.createdAt) }?.value
            if !estimates.isEmpty, w.currentEstimatedValue != expected { problems.append("\(tag): cached value \(String(describing: w.currentEstimatedValue)) != derived \(String(describing: expected))") }

            let days = w.allWearLogs.map { calendar.startOfDay(for: $0.date) }
            if Set(days).count != days.count { problems.append("\(tag): a day is logged twice") }

            for s in w.allTimingSessions {
                if s.measurementCount != s.allMeasurements.count { problems.append("\(tag): session count cache stale") }
                if let rate = s.calculatedRateSecondsPerDay, !rate.isFinite { problems.append("\(tag): non-finite rate") }
                if s.status != .active, s.endDate == nil { problems.append("\(tag): finished session without end date") }
            }
        }

        // No record may be left without a watch.
        let ctx = r.context
        if try ctx.fetch(FetchDescriptor<PricePoint>()).contains(where: { $0.watch == nil }) { problems.append("orphan PricePoint") }
        if try ctx.fetch(FetchDescriptor<TimingSession>()).contains(where: { $0.watch == nil }) { problems.append("orphan TimingSession") }
        if try ctx.fetch(FetchDescriptor<TimingMeasurement>()).contains(where: { $0.session == nil || $0.watch == nil }) { problems.append("orphan TimingMeasurement") }
        if try ctx.fetch(FetchDescriptor<ServiceRecord>()).contains(where: { $0.watch == nil }) { problems.append("orphan ServiceRecord") }
        if try ctx.fetch(FetchDescriptor<ServiceTask>()).contains(where: { $0.watch == nil }) { problems.append("orphan ServiceTask") }
        if try ctx.fetch(FetchDescriptor<WearLog>()).contains(where: { $0.watch == nil }) { problems.append("orphan WearLog") }
        if try ctx.fetch(FetchDescriptor<DreamWatchMetadata>()).contains(where: { $0.watch == nil }) { problems.append("orphan DreamWatchMetadata") }

        // The derived views and the backup round trip walk the whole collection, so they run periodically
        // (see `randomOperationSequences…`) rather than after every single operation.
        guard deep else { return problems }

        // Derived views of the data must agree with it and never trap.
        let summary = PortfolioCalculator.summary(for: watches, currency: "EUR")
        if summary.watchCount != watches.filter({ $0.ownershipStatus == .owned }).count { problems.append("portfolio count mismatch") }
        if summary.currentValue < 0 || summary.investedCapital < 0 { problems.append("negative portfolio totals") }
        _ = CollectionInsightsCalculator.compute(for: watches, currency: "EUR")
        _ = AttentionService.items(for: watches, now: r.clock)
        _ = WearStatistics.overview(for: watches, period: .allTime, now: r.clock)
        for w in watches { _ = MaintenanceOverview.summary(for: w, now: r.clock); _ = WatchTimeline.events(for: w); _ = TimingDashboard.summary(for: w, now: r.clock) }
        let history = PortfolioHistory.snapshots(from: watches, currency: "EUR")
        for range in HistoryRange.allCases {
            let series = PortfolioHistory.series(history.items, range: range, now: r.clock)
            if series.points.contains(where: { !$0.value.isFinite || $0.value < 0 }) { problems.append("bad portfolio series \(range)") }
        }
        for kind in ReportKind.allCases { _ = ReportBuilder.csv(kind, watches: watches, now: r.clock) }
        let backup = CollectionBackup.make(from: watches, now: r.clock)
        let restored = try CollectionBackup.decode(backup.encoded())
        if restored.watches.count != watches.count { problems.append("backup lost watches") }
        if restored.watches.reduce(0, { $0 + $1.pricePoints.count }) != (try ctx.fetchCount(FetchDescriptor<PricePoint>())) { problems.append("backup price points mismatch") }
        return problems
    }

    @Test(arguments: Array(1...8))
    func randomOperationSequencesKeepTheCollectionConsistent(seed: Int) async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        keeper.containers.append(container)
        var runner = Runner(rng: SeededGenerator(seed: UInt64(seed) &* 0x9E37_79B9), context: container.mainContext)
        let steps = 200
        for i in 0..<steps {
            do { try await step(&runner, i) } catch {
                Issue.record("seed \(seed) step \(i) threw \(error). Trail: \(runner.trail.suffix(8))")
                return
            }
            let problems = try invariants(runner, deep: i % 10 == 9 || i == steps - 1)
            if !problems.isEmpty {
                Issue.record("seed \(seed) broke an invariant at step \(i): \(problems). Last operations: \(runner.trail.suffix(6))")
                return
            }
        }
        #expect(!runner.watches().isEmpty || runner.trail.count > 0)
    }
}
