import Foundation

enum InsightsPeriod: String, CaseIterable, Identifiable, Sendable {
    case thisYear, last12Months, allTime

    var id: String { rawValue }

    var title: String {
        switch self {
        case .thisYear: loc("This Year")
        case .last12Months: loc("Last 12 Months")
        case .allTime: loc("All Time")
        }
    }

    /// Inclusive start of the period; `nil` means from the beginning.
    func start(now: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .thisYear: calendar.date(from: calendar.dateComponents([.year], from: now))
        case .last12Months: calendar.date(byAdding: .year, value: -1, to: calendar.startOfDay(for: now))
        case .allTime: nil
        }
    }
}

struct WearSummary: Identifiable, Equatable {
    var id: UUID
    var name: String
    /// Distinct days worn in the period.
    var days: Int
    /// Days the watch was in the collection during the period.
    var daysOwned: Int
    /// This watch's share of all wear days in the period (0...1).
    var share: Double
    var lastWorn: Date?
    /// Purchase price divided by all-time wear days; `nil` without a price or any wear.
    var costPerWear: Decimal?
    var currency: String
}

struct WearOverview: Equatable {
    var period: InsightsPeriod
    var totalDays: Int
    /// Most worn first.
    var summaries: [WearSummary]
    var mostWorn: WearSummary?
    var leastWorn: WearSummary?
}

@MainActor
enum WearStatistics {
    /// A watch must have been owned this long in the period to be called "least worn".
    static let minimumOwnedDays = 30

    static func distinctDays(of watch: Watch, from start: Date?, through end: Date, calendar: Calendar = .current) -> Int {
        Set(watch.allWearLogs.compactMap { log -> Date? in
            let day = calendar.startOfDay(for: log.date)
            if let start, day < calendar.startOfDay(for: start) { return nil }
            return day <= calendar.startOfDay(for: end) ? day : nil
        }).count
    }

    static func daysWornThisYear(_ watch: Watch, now: Date = .now, calendar: Calendar = .current) -> Int {
        distinctDays(of: watch, from: InsightsPeriod.thisYear.start(now: now, calendar: calendar), through: now, calendar: calendar)
    }

    /// How many of the last `window` days the watch was worn, out of the days it has been owned (up to `window`).
    static func recentFrequency(_ watch: Watch, window: Int = 90, now: Date = .now, calendar: Calendar = .current) -> (worn: Int, of: Int) {
        let today = calendar.startOfDay(for: now)
        let windowStart = calendar.date(byAdding: .day, value: -(window - 1), to: today) ?? today
        let ownedFrom = max(windowStart, ownershipStart(of: watch, calendar: calendar))
        let available = max((calendar.dateComponents([.day], from: ownedFrom, to: today).day ?? 0) + 1, 0)
        return (distinctDays(of: watch, from: ownedFrom, through: now, calendar: calendar), available)
    }

    static func overview(for watches: [Watch], period: InsightsPeriod, now: Date = .now, calendar: Calendar = .current) -> WearOverview {
        let owned = watches.filter { $0.ownershipStatus == .owned }
        let periodStart = period.start(now: now, calendar: calendar)
        let today = calendar.startOfDay(for: now)

        var rows: [(Watch, Int, Int)] = []
        for watch in owned {
            let ownedFrom = max(periodStart ?? .distantPast, ownershipStart(of: watch, calendar: calendar))
            let ownedDays = ownedFrom > today ? 0 : (calendar.dateComponents([.day], from: ownedFrom, to: today).day ?? 0) + 1
            rows.append((watch, distinctDays(of: watch, from: periodStart, through: now, calendar: calendar), ownedDays))
        }
        let total = rows.reduce(0) { $0 + $1.1 }

        var unsorted: [WearSummary] = []
        for (watch, days, ownedDays) in rows {
            let allTime = distinctDays(of: watch, from: nil, through: now, calendar: calendar)
            var costPerWear: Decimal?
            if let price = watch.purchasePrice, allTime > 0 { costPerWear = price / Decimal(allTime) }
            let share: Double = total > 0 ? Double(days) / Double(total) : 0
            unsorted.append(WearSummary(
                id: watch.id, name: watch.displayName, days: days, daysOwned: ownedDays, share: share,
                lastWorn: watch.lastWornDate, costPerWear: costPerWear, currency: watch.purchaseCurrency
            ))
        }
        let summaries = unsorted.sorted { (a: WearSummary, b: WearSummary) -> Bool in
            a.days != b.days ? a.days > b.days : a.name < b.name
        }

        let mostWorn = summaries.first { $0.days > 0 }
        let eligible = summaries.filter { $0.daysOwned >= minimumOwnedDays }
        let leastWorn = eligible.count >= 2 ? eligible.last.flatMap { $0.id == mostWorn?.id ? nil : $0 } : nil

        return WearOverview(period: period, totalDays: total, summaries: summaries, mostWorn: mostWorn, leastWorn: leastWorn)
    }

    private static func ownershipStart(of watch: Watch, calendar: Calendar) -> Date {
        calendar.startOfDay(for: watch.purchaseDate ?? watch.createdAt)
    }
}
