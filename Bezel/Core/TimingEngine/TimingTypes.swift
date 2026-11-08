import Foundation

/// One synchronised reading, reduced to plain values for the engine.
struct TimingReading: Sendable, Hashable {
    /// The true-time instant the reading was taken.
    var time: Date
    /// Watch time minus true time, in seconds. Positive means the watch is ahead. May be "wrapped"
    /// into ±30 s (see `TimingEngine.unwrap`).
    var offset: Double
    /// The position the watch was kept in during the interval that ended at this reading.
    var position: TimingPosition = .unknown
}

struct LinearFit: Sendable, Equatable {
    /// Seconds of offset gained per second elapsed.
    var slope: Double
    /// Offset at the first reading, in seconds.
    var intercept: Double
    /// Standard deviation of the residuals (needs three or more points); `nil` with two.
    var residualStdDev: Double?
    var count: Int
    /// Sum of squared time deviations (s²): how well spread in time the readings are.
    var timeSpread: Double

    var secondsPerDay: Double { slope * TimingEngine.secondsPerDay }
}

struct SessionAnalysis: Sendable, Equatable {
    /// Seconds per day; positive means the watch gains.
    var rate: Double
    /// One standard error of `rate`, in seconds per day. Never smaller than the human-sync floor allows.
    var uncertainty: Double
    var usedCount: Int
    var excludedCount: Int
    var duration: TimeInterval
    /// Spread of readings around the fitted line, in seconds (`nil` with only two readings).
    var residualStdDev: Double?
    var confidence: TimingConfidence
    /// The fitted line: `offset = fit.slope × seconds since origin + fit.intercept`.
    var fit: LinearFit
    /// Time of the first reading used; the fit's elapsed time is measured from here.
    var origin: Date
    /// Indices (in time order) of readings left out as outliers.
    var excludedIndices: Set<Int>
}

struct PositionRate: Sendable, Equatable {
    var position: TimingPosition
    /// Seconds per day while in this position.
    var rate: Double
    var uncertainty: Double
    /// Total time observed in this position.
    var observedSeconds: TimeInterval
    var intervalCount: Int
    /// Enough observed time to quote the figure. Unreliable figures should be hidden or flagged.
    var isReliable: Bool
}

struct OvernightSuggestion: Sendable, Equatable {
    var position: TimingPosition
    var positionRate: Double
    var wristRate: Double
    /// Estimated all-day rate if the watch spends `assumedWornFraction` of the day on the wrist and the rest in `position`.
    var estimatedNetRate: Double
    var assumedWornFraction: Double
}

struct SessionRate: Sendable, Equatable {
    var date: Date
    var rate: Double
    var uncertainty: Double
}

struct TrendAnalysis: Sendable, Equatable {
    /// `.speedingUp`: the rate rose (more seconds gained per day). `.slowingDown`: it fell.
    /// `.unknown`: not enough sessions to say anything.
    var trend: TimingTrend
    var baselineRate: Double?
    var recentRate: Double?
    /// Recent minus baseline, in seconds per day.
    var change: Double?
}
