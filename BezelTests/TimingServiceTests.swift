import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct TimingServiceTests {
    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)

    private func makeWatch(_ context: ModelContext) throws -> Watch {
        var draft = WatchDraft(currency: "EUR")
        draft.brand = "Rolex"; draft.model = "Submariner"
        return try WatchEditor.create(from: draft, in: context)
    }

    private func add(_ session: TimingSession, hours: Double, offset: Double, position: TimingPosition = .unknown, in context: ModelContext) throws {
        try TimingService.addMeasurement(to: session, referenceTimestamp: t0.addingTimeInterval(hours * 3600),
                                         watchOffsetSeconds: offset, position: position, in: context)
    }

    @Test func lifecycleStartMeasureEnd() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)

        let session = try TimingService.startSession(for: watch, in: context, now: t0)
        #expect(session.status == .active)
        #expect(try TimingService.startSession(for: watch, in: context) === session)    // one active session at a time
        #expect(throws: TimingError.self) { try TimingService.endSession(session, in: context) }   // nothing measured yet

        try add(session, hours: 0, offset: 0.2, in: context)
        #expect(session.calculatedRateSecondsPerDay == nil)                 // one reading is not a rate
        #expect(session.confidenceLevel == .low)
        #expect(session.measurementCount == 1)

        try add(session, hours: 24, offset: 2.2, in: context)
        try add(session, hours: 48, offset: 4.2, in: context)
        try add(session, hours: 72, offset: 6.2, in: context)
        let rate = try #require(session.calculatedRateSecondsPerDay)
        #expect(abs(rate - 2.0) < 1e-6)
        #expect(session.measurementCount == 4)
        #expect(session.standardDeviation != nil)

        try TimingService.endSession(session, in: context, now: t0.addingTimeInterval(80 * 3600))
        #expect(session.status == .completed && session.endDate != nil)
        #expect(throws: TimingError.self) { try add(session, hours: 96, offset: 8, in: context) }
        #expect(throws: TimingError.self) { try TimingService.cancelSession(session, in: context) }
    }

    @Test func rejectsNonFiniteOffsetsAndAllowsANewSessionAfterEnd() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let session = try TimingService.startSession(for: watch, in: context, now: t0)
        #expect(throws: TimingError.self) { try add(session, hours: 0, offset: .nan, in: context) }
        #expect(session.allMeasurements.isEmpty)

        try add(session, hours: 0, offset: 0, in: context)
        try TimingService.endSession(session, in: context)
        let next = try TimingService.startSession(for: watch, in: context, now: t0.addingTimeInterval(86_400))
        #expect(next !== session && next.status == .active)
    }

    @Test func deletingAMeasurementRecalculates() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let session = try TimingService.startSession(for: watch, in: context, now: t0)
        try add(session, hours: 0, offset: 0, in: context)
        try add(session, hours: 24, offset: 2, in: context)
        let bad = try TimingService.addMeasurement(to: session, referenceTimestamp: t0.addingTimeInterval(48 * 3600),
                                                   watchOffsetSeconds: 30, in: context)
        let distorted = try #require(session.calculatedRateSecondsPerDay)
        try TimingService.deleteMeasurement(bad, in: context)
        let fixed = try #require(session.calculatedRateSecondsPerDay)
        #expect(abs(fixed - 2.0) < 1e-6)
        #expect(abs(distorted - 2.0) > 1)
        #expect(session.measurementCount == 2)
    }

    @Test func cancelledSessionsAreIgnoredByRatesAndPositions() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)

        let good = try TimingService.startSession(for: watch, in: context, now: t0)
        try add(good, hours: 0, offset: 0, in: context)
        try add(good, hours: 24, offset: 1.5, position: .onWrist, in: context)
        try TimingService.endSession(good, in: context)

        let abandoned = try TimingService.startSession(for: watch, in: context, now: t0.addingTimeInterval(86_400 * 3))
        try add(abandoned, hours: 100, offset: 0, in: context)
        try add(abandoned, hours: 124, offset: 20, position: .onWrist, in: context)
        try TimingService.cancelSession(abandoned, in: context)

        #expect(TimingService.sessionRates(of: watch).count == 1)
        let wrist = try #require(TimingService.positionRates(of: watch).first { $0.position == .onWrist })
        #expect(abs(wrist.rate - 1.5) < 1e-6)
        #expect(wrist.intervalCount == 1)
    }

    @Test func sessionTrendComesFromEarlierSessions() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)

        func finishedSession(daysFromStart: Int, rate: Double) throws -> TimingSession {
            let start = t0.addingTimeInterval(Double(daysFromStart) * 86_400)
            let session = try TimingService.startSession(for: watch, in: context, now: start)
            for hours in [0.0, 24, 48, 72] {
                try TimingService.addMeasurement(to: session, referenceTimestamp: start.addingTimeInterval(hours * 3600),
                                                 watchOffsetSeconds: rate / 24 * hours, in: context)
            }
            try TimingService.endSession(session, in: context, now: start.addingTimeInterval(80 * 3600))
            return session
        }
        // Slow for most of a year, then clearly faster in the last three months.
        _ = try finishedSession(daysFromStart: 0, rate: 1.8)
        _ = try finishedSession(daysFromStart: 60, rate: 1.7)
        _ = try finishedSession(daysFromStart: 120, rate: 1.9)
        _ = try finishedSession(daysFromStart: 260, rate: 5.0)
        let latest = try finishedSession(daysFromStart: 300, rate: 5.2)
        #expect(latest.trend == .speedingUp)
        #expect(latest.calculatedRateSecondsPerDay.map { abs($0 - 5.2) < 1e-6 } == true)
    }

    @Test func sampleSessionsAreCalculatedByTheEngineAndYieldPositionInsights() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext)
        let sessions = try container.mainContext.fetch(FetchDescriptor<TimingSession>())
        #expect(sessions.count == 35)

        var completed = 0
        for session in sessions where session.status == .completed {
            let analysis = try #require(TimingEngine.analyze(TimingService.readings(of: session)))
            #expect(session.calculatedRateSecondsPerDay == analysis.rate)       // cache comes from the engine
            #expect(session.confidenceLevel == analysis.confidence)
            #expect(session.confidenceLevel != .low)
            completed += 1
        }
        #expect(completed == 34)

        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let submariner = try #require(watches.first { $0.reference == "126610LV" })
        let summary = TimingDashboard.summary(for: submariner)
        #expect(summary.activeSession != nil)
        #expect(summary.ratePoints.count == 5)
        let suggestion = try #require(summary.overnight)
        #expect(suggestion.position == .crownUp)                  // simulated crown-up rate is 1.2 s/day below the baseline
        let crownUp = try #require(summary.positionRates.first { $0.position == .crownUp })
        let dialUp = try #require(summary.positionRates.first { $0.position == .dialUp })
        #expect(dialUp.rate - crownUp.rate > 1.5)                 // simulated gap is 2.7 s/day

        // The Hublot's simulated rate climbs in the last 90 days, and the engine notices.
        let hublot = try #require(watches.first { $0.brand == "Hublot" })
        #expect(TimingDashboard.summary(for: hublot).trend.trend == .speedingUp)
        let steady = try #require(watches.first { $0.reference == "126334" })
        #expect(TimingDashboard.summary(for: steady).trend.trend == .stable)
    }
}
