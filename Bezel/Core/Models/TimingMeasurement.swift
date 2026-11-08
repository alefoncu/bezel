import Foundation
import SwiftData

/// A single human-synchronised reading. Inherent uncertainty is a fraction of a second.
///
/// `watch` is kept alongside `session` so per-watch queries (position analysis, rate history)
/// do not need to traverse sessions.
@Model
final class TimingMeasurement {
    var id: UUID = UUID()
    /// When the measurement was recorded.
    var timestamp: Date = Date.now
    /// The true-time instant the user pressed SYNC (high-precision wall clock).
    var referenceTimestamp: Date = Date.now
    /// Watch time minus reference time, in seconds. Positive means the watch is ahead.
    var watchOffsetSeconds: Double = 0
    /// How the watch was kept during the interval that ended at this reading (e.g. dial up overnight,
    /// then measured in the morning). Position rates are computed from this.
    var position: TimingPosition = TimingPosition.unknown
    var wearState: WearState = WearState.unknown
    var notes: String = ""
    var createdAt: Date = Date.now
    var watch: Watch?
    var session: TimingSession?

    init(
        referenceTimestamp: Date,
        watchOffsetSeconds: Double,
        position: TimingPosition = .unknown,
        wearState: WearState = .unknown
    ) {
        self.timestamp = referenceTimestamp
        self.referenceTimestamp = referenceTimestamp
        self.watchOffsetSeconds = watchOffsetSeconds
        self.position = position
        self.wearState = wearState
    }
}
