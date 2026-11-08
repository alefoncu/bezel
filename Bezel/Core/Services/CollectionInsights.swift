import Foundation

struct WatchFigure: Equatable, Identifiable {
    var id: UUID
    var name: String
    var value: Decimal
    /// Gain or loss as a fraction of the purchase price, where that applies.
    var fraction: Double?
}

struct AllocationSlice: Identifiable, Equatable {
    var label: String
    var value: Decimal
    var count: Int
    var share: Double
    var id: String { label }
}

struct YearAcquisitions: Identifiable, Equatable {
    var year: Int
    var count: Int
    var spend: Decimal
    var id: Int { year }
}

struct AccuracyFigure: Equatable, Identifiable {
    var id: UUID
    var name: String
    var rate: Double
    var spread: Double?
}

struct NextService: Equatable {
    var watchID: UUID
    var watchName: String
    var title: String
    var date: Date
}

struct CollectionInsights {
    var summary: PortfolioSummary
    var averageValue: Decimal?
    var mostValuable: WatchFigure?
    var highestAppreciation: WatchFigure?
    var largestDepreciation: WatchFigure?
    var brandAllocation: [AllocationSlice]
    var movementAllocation: [AllocationSlice]
    var acquisitions: [YearAcquisitions]
    var mostAccurate: AccuracyFigure?
    var mostStable: AccuracyFigure?
    var nextService: NextService?
}

/// Collection analytics. Each figure answers a question a collector actually asks (what is it worth,
/// what has gained, what runs best), and only watches with the needed data take part: a missing value
/// or a different currency leaves a watch out rather than guessing.
@MainActor
enum CollectionInsightsCalculator {
    static func compute(for watches: [Watch], currency: String, now: Date = .now) -> CollectionInsights {
        let owned = watches.filter { $0.ownershipStatus == .owned }
        let summary = PortfolioCalculator.summary(for: watches, currency: currency)

        let valued = owned.filter { $0.currentEstimatedValue != nil && $0.valuationCurrency == currency }
        let total = valued.reduce(Decimal(0)) { $0 + ($1.currentEstimatedValue ?? 0) }

        func figure(_ watch: Watch) -> WatchFigure {
            WatchFigure(id: watch.id, name: watch.displayName, value: watch.currentEstimatedValue ?? 0, fraction: watch.gainFraction)
        }
        let withGain = valued.filter { $0.gainFraction != nil }

        let accuracy: [(watch: Watch, session: TimingSession)] = owned.compactMap { watch in
            let session = watch.allTimingSessions
                .filter { $0.status != .cancelled && $0.calculatedRateSecondsPerDay != nil && $0.confidenceLevel != .low }
                .max { $0.startDate < $1.startDate }
            return session.map { (watch, $0) }
        }
        func accuracyFigure(_ pair: (watch: Watch, session: TimingSession)) -> AccuracyFigure {
            AccuracyFigure(id: pair.watch.id, name: pair.watch.displayName,
                           rate: pair.session.calculatedRateSecondsPerDay ?? 0, spread: pair.session.standardDeviation)
        }

        let nextTask = owned.flatMap { watch in watch.allServiceTasks.filter { !$0.isCompleted && $0.dueDate != nil }.map { (watch, $0) } }
            .min { ($0.1.dueDate ?? .distantFuture) < ($1.1.dueDate ?? .distantFuture) }

        return CollectionInsights(
            summary: summary,
            averageValue: valued.isEmpty ? nil : total / Decimal(valued.count),
            mostValuable: valued.max { ($0.currentEstimatedValue ?? 0) < ($1.currentEstimatedValue ?? 0) }.map(figure),
            highestAppreciation: withGain.filter { ($0.gainFraction ?? 0) > 0 }.max { ($0.gainFraction ?? 0) < ($1.gainFraction ?? 0) }.map(figure),
            largestDepreciation: withGain.filter { ($0.gainFraction ?? 0) < 0 }.min { ($0.gainFraction ?? 0) < ($1.gainFraction ?? 0) }.map(figure),
            brandAllocation: allocation(valued, total: total) { $0.brand },
            movementAllocation: allocation(valued, total: total) { $0.movementType.title },
            acquisitions: acquisitions(of: watches.filter { $0.ownershipStatus != .dream }, currency: currency),
            mostAccurate: accuracy.min { abs($0.session.calculatedRateSecondsPerDay ?? .infinity) < abs($1.session.calculatedRateSecondsPerDay ?? .infinity) }.map(accuracyFigure),
            mostStable: accuracy.filter { $0.session.standardDeviation != nil }
                .min { ($0.session.standardDeviation ?? .infinity) < ($1.session.standardDeviation ?? .infinity) }.map(accuracyFigure),
            nextService: nextTask.flatMap { watch, task in
                task.dueDate.map { NextService(watchID: watch.id, watchName: watch.displayName, title: task.title, date: $0) }
            }
        )
    }

    private static func allocation(_ watches: [Watch], total: Decimal, key: (Watch) -> String) -> [AllocationSlice] {
        guard total > 0 else { return [] }
        var buckets: [String: (value: Decimal, count: Int)] = [:]
        for watch in watches {
            var bucket = buckets[key(watch)] ?? (0, 0)
            bucket.value += watch.currentEstimatedValue ?? 0
            bucket.count += 1
            buckets[key(watch)] = bucket
        }
        return buckets.map { label, bucket in
            AllocationSlice(label: label, value: bucket.value, count: bucket.count,
                            share: NSDecimalNumber(decimal: bucket.value / total).doubleValue)
        }.sorted { $0.value != $1.value ? $0.value > $1.value : $0.label < $1.label }
    }

    private static func acquisitions(of watches: [Watch], currency: String, calendar: Calendar = .current) -> [YearAcquisitions] {
        var years: [Int: (count: Int, spend: Decimal)] = [:]
        for watch in watches {
            guard let date = watch.purchaseDate else { continue }
            let year = calendar.component(.year, from: date)
            var entry = years[year] ?? (0, 0)
            entry.count += 1
            if watch.purchaseCurrency == currency, let price = watch.purchasePrice { entry.spend += price }
            years[year] = entry
        }
        return years.map { YearAcquisitions(year: $0.key, count: $0.value.count, spend: $0.value.spend) }.sorted { $0.year < $1.year }
    }
}
