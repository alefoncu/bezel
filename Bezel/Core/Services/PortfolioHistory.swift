import Foundation

/// A watch reduced to plain values so portfolio maths is pure, fast and testable.
struct WatchValuation: Sendable {
    var id: UUID
    var currency: String
    /// When the watch entered the collection.
    var entered: Date
    /// When it left (archived or sold); `nil` if still in the collection.
    var left: Date?
    var cost: Double?
    /// Oldest first.
    var points: [ValuePoint]

    func isPresent(at date: Date) -> Bool {
        entered <= date && (left.map { date < $0 } ?? true)
    }

    /// The latest known value at or before `date`, or `nil` if there is no data yet.
    func value(at date: Date) -> Double? {
        var low = 0, high = points.count
        while low < high {
            let mid = (low + high) / 2
            if points[mid].date <= date { low = mid + 1 } else { high = mid }
        }
        return low == 0 ? nil : points[low - 1].value
    }
}

struct PortfolioPerformance: Equatable, Sendable {
    var change: Double
    var fraction: Double?
}

struct PortfolioSeries: Sendable {
    var points: [ValuePoint] = []
    var performance: PortfolioPerformance?
    /// True when some watches lacked value data for part of the period, so totals may be understated.
    var isPartial = false
    /// Plain-language caveats to show under the chart.
    var notes: [String] = []
}

enum PortfolioHistory {
    @MainActor
    static func snapshots(from watches: [Watch], currency: String) -> (items: [WatchValuation], excluded: Int) {
        var items: [WatchValuation] = []
        var excluded = 0
        for watch in watches where watch.ownershipStatus != .dream {
            guard watch.valuationCurrency == currency else {
                if watch.ownershipStatus == .owned { excluded += 1 }
                continue
            }
            let points = ValueHistory.points(for: watch)
            let entered = watch.purchaseDate ?? points.first?.date ?? watch.createdAt
            let left: Date? = switch watch.ownershipStatus {
            case .archived: watch.archivedAt ?? watch.updatedAt
            case .sold: watch.archivedAt ?? watch.updatedAt
            default: nil
            }
            let cost = watch.purchaseCurrency == currency ? watch.purchasePrice.map { NSDecimalNumber(decimal: $0).doubleValue } : nil
            items.append(WatchValuation(id: watch.id, currency: currency, entered: entered, left: left, cost: cost, points: points))
        }
        return (items, excluded)
    }

    /// Collection value over time. Each date counts only watches that were in the collection then,
    /// valued at their latest known estimate, so history is never rebuilt from today's value.
    static func series(
        _ items: [WatchValuation],
        range: HistoryRange,
        now: Date = .now,
        calendar: Calendar = .current,
        sampleCount: Int = 60
    ) -> PortfolioSeries {
        guard let earliest = items.map(\.entered).min() else { return PortfolioSeries() }
        let start = max(range.startDate(now: now, calendar: calendar) ?? earliest, earliest)
        var result = PortfolioSeries()

        let dates: [Date]
        if start < now {
            let count = max(sampleCount, 2)
            let step = now.timeIntervalSince(start) / Double(count - 1)
            dates = (0..<count).map { start.addingTimeInterval(step * Double($0)) }
        } else {
            dates = [now]
        }

        for date in dates {
            var total = 0.0
            var counted = 0
            for item in items where item.isPresent(at: date) {
                if let value = item.value(at: date) {
                    total += value
                    counted += 1
                } else {
                    result.isPartial = true
                }
            }
            if counted > 0 { result.points.append(ValuePoint(date: date, value: total)) }
        }

        result.performance = performance(items, range: range, start: start, end: now)

        let added = items.filter { $0.entered > start && $0.entered <= now }.count
        if added > 0 {
            result.notes.append(plural(added, "Includes %lld watch added during this period.", "Includes %lld watches added during this period."))
        }
        if result.isPartial {
            result.notes.append(loc("Some watches have no value data for part of this period, so earlier totals may be understated."))
        }
        return result
    }

    /// All time: gain over purchase price. Other ranges: change in value of watches owned throughout,
    /// so buying a watch is never reported as performance.
    private static func performance(_ items: [WatchValuation], range: HistoryRange, start: Date, end: Date) -> PortfolioPerformance? {
        var change = 0.0
        var basis = 0.0
        var any = false
        for item in items where item.isPresent(at: end) {
            guard let endValue = item.value(at: end) else { continue }
            if range == .all {
                guard let cost = item.cost else { continue }
                change += endValue - cost
                basis += cost
            } else {
                guard item.isPresent(at: start), let startValue = item.value(at: start) else { continue }
                change += endValue - startValue
                basis += startValue
            }
            any = true
        }
        guard any else { return nil }
        return PortfolioPerformance(change: change, fraction: basis > 0 ? change / basis : nil)
    }
}
