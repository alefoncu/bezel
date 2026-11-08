import Foundation
import SwiftData

/// A series of measurements taken over hours or days. The calculated fields are a cache
/// written by the TimingEngine (Phase 5); measurements remain the source of truth.
@Model
final class TimingSession {
    var id: UUID = UUID()
    var startDate: Date = Date.now
    var endDate: Date?
    var status: TimingSessionStatus = TimingSessionStatus.active
    var calculatedRateSecondsPerDay: Double?
    var measurementCount: Int = 0
    var standardDeviation: Double?
    var confidenceLevel: TimingConfidence = TimingConfidence.low
    var trend: TimingTrend = TimingTrend.unknown
    var notes: String = ""
    var watch: Watch?
    @Relationship(deleteRule: .cascade, inverse: \TimingMeasurement.session)
    var measurements: [TimingMeasurement]?

    init(startDate: Date = .now, status: TimingSessionStatus = .active) {
        self.startDate = startDate
        self.status = status
    }

    var allMeasurements: [TimingMeasurement] { measurements ?? [] }
}
