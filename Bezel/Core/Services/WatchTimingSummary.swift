import Foundation

enum TimingRange: String, CaseIterable, Identifiable, Sendable {
    case sevenDays = "7D", thirtyDays = "30D", threeMonths = "3M", oneYear = "1Y", all = "ALL"

    var id: String { rawValue }
    var label: String { loc(rawValue) }

    func startDate(now: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .sevenDays: calendar.date(byAdding: .day, value: -7, to: now)
        case .thirtyDays: calendar.date(byAdding: .day, value: -30, to: now)
        case .threeMonths: calendar.date(byAdding: .month, value: -3, to: now)
        case .oneYear: calendar.date(byAdding: .year, value: -1, to: now)
        case .all: nil
        }
    }
}

/// One session's result, placed on the rate-history chart.
struct RatePoint: Identifiable, Equatable {
    var id: UUID
    /// Middle of the session's measurements.
    var date: Date
    var rate: Double
    var uncertainty: Double
    var confidence: TimingConfidence
    var isActive: Bool
}

struct MeasurementRow: Identifiable, Equatable {
    var id: UUID
    var sessionID: UUID
    var sessionStart: Date
    var date: Date
    var position: TimingPosition
    var wearState: WearState
    /// Time since the session's first measurement.
    var elapsed: TimeInterval
    /// Offset after unwrapping, in seconds.
    var offset: Double
    /// Rate over the interval since the previous reading; `nil` when the interval is too short to mean much.
    var intervalRate: Double?
    var isExcluded: Bool
    var notes: String
}

struct WatchTimingSummary {
    var ratePoints: [RatePoint]
    /// The latest session that has a rate (an in-progress session counts once it has two readings).
    var current: RatePoint?
    var average30: Double?
    var average90: Double?
    var average365: Double?
    var trend: TrendAnalysis
    var positionRates: [PositionRate]
    var overnight: OvernightSuggestion?
    var health: HealthAssessment
    var activeSession: TimingSession?
    /// Newest first.
    var sessions: [TimingSession]
}

@MainActor
enum TimingDashboard {
    static func summary(for watch: Watch, now: Date = .now) -> WatchTimingSummary {
        let sessions = watch.allTimingSessions.filter { $0.status != .cancelled }.sorted { $0.startDate > $1.startDate }

        var points: [RatePoint] = []
        for session in sessions.reversed() {
            guard let analysis = TimingEngine.analyze(TimingService.readings(of: session)) else { continue }
            let times = session.allMeasurements.map(\.referenceTimestamp)
            guard let first = times.min(), let last = times.max() else { continue }
            points.append(RatePoint(
                id: session.id,
                date: first.addingTimeInterval(last.timeIntervalSince(first) / 2),
                rate: analysis.rate,
                uncertainty: analysis.uncertainty,
                confidence: analysis.confidence,
                isActive: session.status == .active
            ))
        }

        let rates = points.map { SessionRate(date: $0.date, rate: $0.rate, uncertainty: $0.uncertainty) }
        let positionRates = TimingService.positionRates(of: watch)
        return WatchTimingSummary(
            ratePoints: points,
            current: points.last,
            average30: TimingEngine.averageRate(of: rates, withinDays: 30, now: now),
            average90: TimingEngine.averageRate(of: rates, withinDays: 90, now: now),
            average365: TimingEngine.averageRate(of: rates, withinDays: 365, now: now),
            trend: TimingEngine.trend(of: rates, now: now),
            positionRates: positionRates,
            overnight: TimingEngine.overnightSuggestion(from: positionRates),
            health: WatchHealthService.assess(watch, now: now),
            activeSession: sessions.first { $0.status == .active },
            sessions: sessions
        )
    }

    /// Measurements of the watch's non-cancelled sessions, newest first.
    static func measurementRows(for watch: Watch, limit: Int = 300) -> [MeasurementRow] {
        var all: [MeasurementRow] = []
        for session in watch.allTimingSessions where session.status != .cancelled {
            all += rows(for: session)
        }
        return Array(all.sorted { $0.date > $1.date }.prefix(limit))
    }

    /// One session's measurements in time order.
    static func rows(for session: TimingSession) -> [MeasurementRow] {
        let sorted = session.allMeasurements.sorted { $0.referenceTimestamp < $1.referenceTimestamp }
        guard let first = sorted.first else { return [] }
        let readings = TimingEngine.unwrap(sorted.map {
            TimingReading(time: $0.referenceTimestamp, offset: $0.watchOffsetSeconds, position: $0.position)
        })
        let excluded = TimingEngine.analyze(readings)?.excludedIndices ?? []

        return sorted.enumerated().map { index, measurement in
            var intervalRate: Double?
            if index > 0 {
                let interval = measurement.referenceTimestamp.timeIntervalSince(sorted[index - 1].referenceTimestamp)
                if interval >= TimingEngine.minimumIntervalForPosition {
                    intervalRate = (readings[index].offset - readings[index - 1].offset) / interval * TimingEngine.secondsPerDay
                }
            }
            return MeasurementRow(
                id: measurement.id, sessionID: session.id, sessionStart: session.startDate,
                date: measurement.referenceTimestamp, position: measurement.position, wearState: measurement.wearState,
                elapsed: measurement.referenceTimestamp.timeIntervalSince(first.referenceTimestamp),
                offset: readings[index].offset, intervalRate: intervalRate,
                isExcluded: excluded.contains(index), notes: measurement.notes
            )
        }
    }
}
