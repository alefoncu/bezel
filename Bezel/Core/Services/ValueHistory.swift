import Foundation

enum HistoryRange: String, CaseIterable, Identifiable, Sendable {
    case oneMonth = "1M", sixMonths = "6M", oneYear = "1Y", fiveYears = "5Y", all = "ALL"

    var id: String { rawValue }
    /// Short label for the range picker.
    var label: String { loc(rawValue) }

    /// `nil` means "from the beginning".
    func startDate(now: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .oneMonth: calendar.date(byAdding: .month, value: -1, to: now)
        case .sixMonths: calendar.date(byAdding: .month, value: -6, to: now)
        case .oneYear: calendar.date(byAdding: .year, value: -1, to: now)
        case .fiveYears: calendar.date(byAdding: .year, value: -5, to: now)
        case .all: nil
        }
    }

    var description: String {
        switch self {
        case .oneMonth: loc("Past month")
        case .sixMonths: loc("Past 6 months")
        case .oneYear: loc("Past year")
        case .fiveYears: loc("Past 5 years")
        case .all: loc("All time")
        }
    }
}

struct ValuePoint: Hashable, Sendable {
    var date: Date
    var value: Double
}

/// Per-watch value series for charts.
enum ValueHistory {
    /// All points in the watch's valuation currency (purchase price included as the first known value), oldest first.
    @MainActor
    static func points(for watch: Watch) -> [ValuePoint] {
        watch.allPricePoints
            .filter { $0.currency == watch.valuationCurrency }
            .sorted { $0.date < $1.date }
            .map { ValuePoint(date: $0.date, value: NSDecimalNumber(decimal: $0.value).doubleValue) }
    }

    /// Restricts to a range. The last value before the range is carried to its start so the line has no gap.
    static func clip(_ points: [ValuePoint], to range: HistoryRange, now: Date, calendar: Calendar = .current) -> [ValuePoint] {
        guard let start = range.startDate(now: now, calendar: calendar) else { return points }
        let inside = points.filter { $0.date >= start }
        if let carried = points.last(where: { $0.date < start }) {
            return [ValuePoint(date: start, value: carried.value)] + inside
        }
        return inside
    }

    /// Reduces a long series to at most `maxCount` points by keeping the last point of each time bucket
    /// (and always the first and last), so charts stay fast with thousands of records.
    static func downsample(_ points: [ValuePoint], maxCount: Int) -> [ValuePoint] {
        guard points.count > maxCount, let first = points.first, let last = points.last else { return points }
        // Tiny limits keep the end points: a chart can't be drawn from fewer, and "at most N" always holds.
        guard maxCount > 0 else { return [] }
        if maxCount == 1 { return [last] }
        if maxCount == 2 { return [first, last] }
        let span = last.date.timeIntervalSince(first.date)
        guard span > 0 else { return [first, last] }
        let bucketCount = maxCount - 2
        var buckets: [Int: ValuePoint] = [:]
        for point in points.dropFirst().dropLast() {
            let index = min(Int(point.date.timeIntervalSince(first.date) / span * Double(bucketCount)), bucketCount - 1)
            buckets[index] = point        // later points overwrite: last of each bucket wins
        }
        return [first] + buckets.keys.sorted().compactMap { buckets[$0] } + [last]
    }
}
