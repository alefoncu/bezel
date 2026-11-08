import Foundation

extension TimingEngine {
    /// Intervals shorter than this say too little about a rate to attribute to a position.
    static let minimumIntervalForPosition: TimeInterval = 3 * 3600
    /// A position needs this much observed time before its rate is quoted.
    static let minimumObservedForPosition: TimeInterval = 12 * 3600

    /// Rate by position. The rate over each interval between consecutive readings of one session is
    /// credited to the position recorded on the later reading (the position held during that interval).
    /// Intervals are never formed across sessions, and `.unknown` is ignored.
    static func positionRates(sessions: [[TimingReading]]) -> [PositionRate] {
        struct Accumulator { var offsetChange = 0.0; var seconds = 0.0; var count = 0 }
        var totals: [TimingPosition: Accumulator] = [:]

        for session in sessions {
            let readings = unwrap(session)
            for (previous, current) in zip(readings, readings.dropFirst()) {
                let interval = current.time.timeIntervalSince(previous.time)
                guard interval >= minimumIntervalForPosition, current.position != .unknown else { continue }
                var accumulator = totals[current.position] ?? Accumulator()
                accumulator.offsetChange += current.offset - previous.offset
                accumulator.seconds += interval
                accumulator.count += 1
                totals[current.position] = accumulator
            }
        }

        return TimingPosition.allCases.compactMap { position in
            guard let total = totals[position], total.seconds > 0 else { return nil }
            // Each interval's offset change carries √2·σ of sync error; summing k of them gives σ·√(2k).
            let uncertainty = assumedSyncUncertainty * (2 * Double(total.count)).squareRoot() / total.seconds * secondsPerDay
            return PositionRate(
                position: position,
                rate: total.offsetChange / total.seconds * secondsPerDay,
                uncertainty: uncertainty,
                observedSeconds: total.seconds,
                intervalCount: total.count,
                isReliable: total.seconds >= minimumObservedForPosition
            )
        }
    }

    /// The resting position whose estimated all-day rate is closest to zero, given how the watch
    /// performs on the wrist. Needs a reliable wrist rate and at least two reliable resting
    /// positions to compare. This is an estimate from the user's own data, not regulation advice.
    static func overnightSuggestion(from rates: [PositionRate], assumedWornFraction: Double = 2.0 / 3.0) -> OvernightSuggestion? {
        guard let wrist = rates.first(where: { $0.position == .onWrist && $0.isReliable }) else { return nil }
        let resting = rates.filter { $0.position != .onWrist && $0.position != .unknown && $0.isReliable }
        guard resting.count >= 2 else { return nil }

        let candidates = resting.map { rest in
            (rest, assumedWornFraction * wrist.rate + (1 - assumedWornFraction) * rest.rate)
        }
        guard let best = candidates.min(by: { abs($0.1) < abs($1.1) }) else { return nil }
        return OvernightSuggestion(
            position: best.0.position,
            positionRate: best.0.rate,
            wristRate: wrist.rate,
            estimatedNetRate: best.1,
            assumedWornFraction: assumedWornFraction
        )
    }
}
