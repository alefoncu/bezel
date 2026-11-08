import Foundation
import SwiftData
import Testing
@testable import Bezel

/// A large collection: hundreds of watches with thousands of valuations, timing measurements and wear days.
/// Each operation the screens rely on must stay comfortably interactive. Limits are deliberately generous so
/// the test catches order-of-magnitude regressions, not noise.
@MainActor
struct PerformanceTests {
    static let watchCount = 300
    static let pricePointsPerWatch = 40
    static let sessionsPerWatch = 3
    static let wearDaysPerWatch = 40

    private func makeLargeCollection(_ context: ModelContext) throws -> [Watch] {
        let now = Date.now
        let calendar = Calendar.current
        var watches: [Watch] = []
        for index in 0..<Self.watchCount {
            let watch = Watch(brand: "Brand \(index % 25)", model: "Model \(index)", reference: "REF-\(index)")
            context.insert(watch)
            watch.purchaseDate = calendar.date(byAdding: .day, value: -(400 + index), to: now)
            watch.purchasePrice = Decimal(1_000 + index * 10)
            watch.currentEstimatedValue = Decimal(1_200 + index * 12)
            watch.insuranceValue = Decimal(1_500 + index * 12)
            watch.serialNumber = "SN\(index)"
            watch.movementType = index % 7 == 0 ? .manual : .automatic
            for i in 0..<Self.pricePointsPerWatch {
                let point = PricePoint(date: calendar.date(byAdding: .day, value: -(Self.pricePointsPerWatch - i) * 10, to: now) ?? now,
                                       value: Decimal(1_000 + index * 10 + i * 5), currency: "EUR", source: .mock, isManual: false)
                context.insert(point)
                point.watch = watch
            }
            for s in 0..<Self.sessionsPerWatch {
                let start = calendar.date(byAdding: .day, value: -(40 + s * 60), to: now) ?? now
                let session = TimingSession(startDate: start, status: .completed)
                context.insert(session)
                session.watch = watch
                for m in 0..<5 {
                    let measurement = TimingMeasurement(referenceTimestamp: start.addingTimeInterval(Double(m) * 14 * 3600),
                                                        watchOffsetSeconds: Double(m) * 0.4 + Double(index % 5), position: m == 2 ? .dialUp : .onWrist)
                    context.insert(measurement)
                    measurement.session = session
                    measurement.watch = watch
                }
                TimingService.recalculate(session)
            }
            let record = ServiceRecord(date: calendar.date(byAdding: .month, value: -(index % 30 + 1), to: now) ?? now, serviceType: .inspection, serviceProvider: "Provider \(index % 9)")
            context.insert(record)
            record.watch = watch
            let task = ServiceTask(kind: .fullService, title: "Full service", dueDate: calendar.date(byAdding: .day, value: index % 200, to: now))
            context.insert(task)
            task.watch = watch
            let document = WatchDocument(name: "Invoice \(index)", type: .purchaseInvoice)
            context.insert(document)
            document.watch = watch
            for d in 0..<Self.wearDaysPerWatch {
                let log = WearLog(date: calendar.startOfDay(for: calendar.date(byAdding: .day, value: -d * 3, to: now) ?? now))
                context.insert(log)
                log.watch = watch
            }
            watches.append(watch)
        }
        try context.save()
        return watches
    }

    private func measure(_ name: String, limit: Duration, _ work: () throws -> Void) rethrows -> Duration {
        let clock = ContinuousClock()
        let elapsed = try clock.measure(work)
        print("PERF \(name): \(elapsed)")
        #expect(elapsed < limit, "\(name) took \(elapsed), over \(limit)")
        return elapsed
    }

    @Test func screensStayResponsiveAtScale() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let generation = try ContinuousClock().measure { _ = try makeLargeCollection(context) }
        print("PERF generating \(Self.watchCount) watches: \(generation)")

        // What the screens do: they @Query everything, then compute from the result.
        var watches: [Watch] = []
        _ = try measure("fetch all watches", limit: .seconds(2)) { watches = try context.fetch(FetchDescriptor<Watch>()) }
        #expect(watches.count == Self.watchCount)

        _ = measure("portfolio summary", limit: .seconds(2)) { _ = PortfolioCalculator.summary(for: watches, currency: "EUR") }
        _ = measure("portfolio history (all time)", limit: .seconds(4)) {
            let snapshots = PortfolioHistory.snapshots(from: watches, currency: "EUR")
            let series = PortfolioHistory.series(snapshots.items, range: .all)
            #expect(series.points.count > 10)
        }
        // A screen redraws without reloading: the second pass over already-loaded records must be far cheaper.
        let warmHistory = measure("portfolio history, warm", limit: .seconds(1)) {
            let snapshots = PortfolioHistory.snapshots(from: watches, currency: "EUR")
            _ = PortfolioHistory.series(snapshots.items, range: .all)
        }
        #expect(warmHistory < .milliseconds(500))
        _ = measure("collection insights", limit: .seconds(3)) { _ = CollectionInsightsCalculator.compute(for: watches, currency: "EUR") }
        _ = measure("wear overview (all time)", limit: .seconds(3)) { _ = WearStatistics.overview(for: watches, period: .allTime) }
        let warmWear = measure("wear overview, warm", limit: .seconds(1)) { _ = WearStatistics.overview(for: watches, period: .thisYear) }
        #expect(warmWear < .milliseconds(500))
        _ = measure("attention items", limit: .seconds(3)) { _ = AttentionService.items(for: watches) }
        _ = measure("maintenance rows", limit: .seconds(4)) { _ = watches.map(MaintenanceRow.init) }
        _ = measure("global search", limit: .seconds(2)) {
            let results = GlobalSearch.results(in: watches, query: "Provider 3")
            #expect(!results.services.isEmpty)
        }
        _ = measure("quick action catalog + filter", limit: .seconds(2)) {
            let router = AppRouter(section: .overview)
            let all = QuickActionCatalog.actions(router: router, watches: watches) {}
            #expect(!QuickActionCatalog.filter(all, query: "model 29").isEmpty)
        }
        _ = measure("all CSV reports", limit: .seconds(6)) {
            for kind in ReportKind.allCases { _ = ReportBuilder.csv(kind, watches: watches) }
        }
        _ = try measure("JSON backup", limit: .seconds(6)) {
            let data = try CollectionBackup.make(from: watches).encoded()
            print("PERF backup size: \(data.count / 1024) KB")
        }
        let one = try #require(watches.first)
        _ = measure("one watch's timing dashboard", limit: .seconds(1)) { _ = TimingDashboard.summary(for: one) }
        _ = measure("one watch's value history", limit: .seconds(1)) { _ = ValueHistory.points(for: one) }

        // A new valuation on a watch with a long history stays instant.
        _ = try measure("record a valuation", limit: .seconds(1)) {
            try MarketValueService.recordManual(value: 2_000, date: .now, for: one, in: context)
        }
    }

    @Test func chartDownsamplingKeepsHugeSeriesBounded() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let points = (0..<50_000).map { ValuePoint(date: start.addingTimeInterval(Double($0) * 3600), value: Double($0 % 977)) }
        var reduced: [ValuePoint] = []
        _ = measure("downsample 50k points", limit: .seconds(1)) { reduced = ValueHistory.downsample(points, maxCount: 200) }
        #expect(reduced.count <= 200 && reduced.first == points.first && reduced.last == points.last)
    }
}
