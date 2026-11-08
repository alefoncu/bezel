import Foundation
import SwiftData

enum TimingError: LocalizedError {
    case sessionNotActive
    case noMeasurements
    case invalidOffset
    case futureTimestamp

    var errorDescription: String? {
        switch self {
        case .sessionNotActive: loc("This timing session has ended. Start a new session to add measurements.")
        case .noMeasurements: loc("A session needs at least one measurement. Cancel it instead if you don't want to keep it.")
        case .invalidOffset: loc("That measurement isn't a valid number of seconds.")
        case .futureTimestamp: loc("A measurement can't be taken in the future. Check the clock on this Mac.")
        }
    }
}

/// Timing session lifecycle and the cached results on `TimingSession`. Measurements are the source
/// of truth; every change recalculates the cache with the `TimingEngine`.
@MainActor
enum TimingService {
    /// Starts a session, or returns the watch's active one: only one can be in progress at a time.
    @discardableResult
    static func startSession(for watch: Watch, in context: ModelContext, now: Date = .now) throws -> TimingSession {
        if let active = watch.allTimingSessions.first(where: { $0.status == .active }) { return active }
        let session = TimingSession(startDate: now, status: .active)
        context.insert(session)
        session.watch = watch
        try context.save()
        return session
    }

    @discardableResult
    static func addMeasurement(
        to session: TimingSession,
        referenceTimestamp: Date,
        watchOffsetSeconds: Double,
        position: TimingPosition = .unknown,
        wearState: WearState = .unknown,
        notes: String = "",
        in context: ModelContext,
        now: Date = .now
    ) throws -> TimingMeasurement {
        guard session.status == .active else { throw TimingError.sessionNotActive }
        guard watchOffsetSeconds.isFinite else { throw TimingError.invalidOffset }
        guard referenceTimestamp <= now.addingTimeInterval(60) else { throw TimingError.futureTimestamp }

        let measurement = TimingMeasurement(
            referenceTimestamp: referenceTimestamp, watchOffsetSeconds: watchOffsetSeconds,
            position: position, wearState: wearState
        )
        measurement.notes = notes
        measurement.createdAt = now
        context.insert(measurement)
        measurement.session = session
        measurement.watch = session.watch
        recalculate(session)
        try context.save()
        return measurement
    }

    static func deleteMeasurement(_ measurement: TimingMeasurement, in context: ModelContext) throws {
        let session = measurement.session
        context.delete(measurement)
        try context.save()
        if let session {
            recalculate(session)
            try context.save()
        }
    }

    static func endSession(_ session: TimingSession, in context: ModelContext, now: Date = .now) throws {
        guard session.status == .active else { throw TimingError.sessionNotActive }
        guard !session.allMeasurements.isEmpty else { throw TimingError.noMeasurements }
        session.status = .completed
        session.endDate = now
        recalculate(session)
        try context.save()
    }

    /// Cancelled sessions keep their measurements but are ignored by rates, averages and trends.
    static func cancelSession(_ session: TimingSession, in context: ModelContext, now: Date = .now) throws {
        guard session.status == .active else { throw TimingError.sessionNotActive }
        session.status = .cancelled
        session.endDate = now
        try context.save()
    }

    // MARK: - Calculation

    static func readings(of session: TimingSession) -> [TimingReading] {
        session.allMeasurements.map {
            TimingReading(time: $0.referenceTimestamp, offset: $0.watchOffsetSeconds, position: $0.position)
        }
    }

    /// Rewrites the cached rate, spread, confidence and trend from the session's measurements.
    static func recalculate(_ session: TimingSession) {
        let analysis = TimingEngine.analyze(readings(of: session))
        session.measurementCount = session.allMeasurements.count
        session.calculatedRateSecondsPerDay = analysis?.rate
        session.standardDeviation = analysis?.residualStdDev
        session.confidenceLevel = analysis?.confidence ?? .low
        session.trend = trend(for: session).trend
    }

    /// Trend as of this session: its own date and the finished sessions before it.
    static func trend(for session: TimingSession) -> TrendAnalysis {
        guard let watch = session.watch else { return TrendAnalysis(trend: .unknown) }
        let asOf = session.allMeasurements.map(\.referenceTimestamp).max() ?? session.startDate
        let rates = sessionRates(of: watch).filter { $0.date <= asOf }
        return TimingEngine.trend(of: rates, now: asOf)
    }

    /// Cached rates of the watch's non-cancelled sessions, for averages and trends.
    static func sessionRates(of watch: Watch) -> [SessionRate] {
        watch.allTimingSessions.compactMap { session in
            guard session.status != .cancelled, let rate = session.calculatedRateSecondsPerDay,
                  let analysis = TimingEngine.analyze(readings(of: session)) else { return nil }
            return SessionRate(date: session.startDate, rate: rate, uncertainty: analysis.uncertainty)
        }
    }

    /// Rate by position across all of a watch's non-cancelled sessions.
    static func positionRates(of watch: Watch) -> [PositionRate] {
        let sessions = watch.allTimingSessions.filter { $0.status != .cancelled }.map(readings(of:))
        return TimingEngine.positionRates(sessions: sessions)
    }
}
