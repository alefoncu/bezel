import Foundation

/// Statistics for human-synchronised timing readings.
///
/// What this can and cannot claim: each reading carries roughly a quarter of a second of
/// human reaction error (`assumedSyncUncertainty`), so short sessions give wide uncertainty and
/// are labelled low confidence. Results estimate how the watch ran for the user; they are not a
/// substitute for a timegrapher or a watchmaker's measurement.
enum TimingEngine {
    static let secondsPerDay = 86_400.0

    /// Assumed 1σ error of a single SYNC press, in seconds. A floor on noise: with few readings the
    /// data can look more consistent than the method can really support.
    static let assumedSyncUncertainty = 0.3

    // Confidence thresholds.
    static let minimumDuration: TimeInterval = 12 * 3600
    static let highConfidenceDuration: TimeInterval = 48 * 3600
    static let maximumLowUncertainty = 3.0        // s/day; above this confidence is low
    static let maximumHighUncertainty = 1.0       // s/day; at or below this (with other conditions) confidence is high

    // MARK: - Offsets

    /// Offset for a SYNC pressed when the watch's second hand is exactly at 12: the watch shows a whole
    /// minute while the true time has some seconds. Assumes the watch is within ±30 s of true time.
    static func offset(atReference reference: Date) -> Double {
        let seconds = reference.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
        let intoMinute = seconds < 0 ? seconds + 60 : seconds
        return intoMinute < 30 ? -intoMinute : 60 - intoMinute
    }

    /// Makes offsets continuous. SYNC offsets are wrapped into ±30 s, so a watch drifting several
    /// seconds a day "jumps" by a minute after a few days. Each reading is shifted by whole minutes
    /// to be nearest the previous one, assuming consecutive readings differ by under 30 s. Already
    /// continuous data is unchanged. Set the watch, then start a new session: a manual correction
    /// between readings would be misread as drift.
    static func unwrap(_ readings: [TimingReading]) -> [TimingReading] {
        var result = readings.sorted { $0.time < $1.time }
        guard var previous = result.first?.offset else { return result }
        for index in result.indices.dropFirst() {
            var offset = result[index].offset
            let jumps = ((offset - previous) / 60).rounded()
            offset -= jumps * 60
            result[index].offset = offset
            previous = offset
        }
        return result
    }

    // MARK: - Regression

    /// Ordinary least squares of offset against elapsed seconds: `offset = slope × elapsed + intercept`.
    /// `nil` for fewer than two readings or readings all at the same instant.
    static func fit(_ readings: [TimingReading]) -> LinearFit? {
        guard readings.count >= 2, let origin = readings.map(\.time).min() else { return nil }
        let xs = readings.map { $0.time.timeIntervalSince(origin) }
        let ys = readings.map(\.offset)
        let n = Double(readings.count)
        let meanX = xs.reduce(0, +) / n
        let meanY = ys.reduce(0, +) / n
        var sxx = 0.0, sxy = 0.0
        for (x, y) in zip(xs, ys) {
            sxx += (x - meanX) * (x - meanX)
            sxy += (x - meanX) * (y - meanY)
        }
        guard sxx > 0 else { return nil }
        let slope = sxy / sxx
        let intercept = meanY - slope * meanX

        var residualStdDev: Double?
        if readings.count >= 3 {
            var sse = 0.0
            for (x, y) in zip(xs, ys) {
                let residual = y - (slope * x + intercept)
                sse += residual * residual
            }
            residualStdDev = (sse / (n - 2)).squareRoot()
        }
        return LinearFit(slope: slope, intercept: intercept, residualStdDev: residualStdDev,
                         count: readings.count, timeSpread: sxx)
    }

    /// 1σ uncertainty of the fitted rate, in seconds per day, never below what the sync error allows.
    static func uncertainty(of fit: LinearFit) -> Double {
        let sigma = max(fit.residualStdDev ?? 0, assumedSyncUncertainty)
        return sigma / fit.timeSpread.squareRoot() * secondsPerDay
    }

    // MARK: - Outliers

    /// Indices (into `readings`, assumed unwrapped and time-sorted) of readings that sit far from a
    /// robust Theil–Sen line. Needs five or more readings and rejects at most a fifth of them, worst first.
    static func outlierIndices(in readings: [TimingReading]) -> Set<Int> {
        let n = readings.count
        guard n >= 5, let origin = readings.first?.time else { return [] }
        let xs = readings.map { $0.time.timeIntervalSince(origin) }
        let ys = readings.map(\.offset)

        var slopes: [Double] = []
        for i in 0..<n {
            for j in (i + 1)..<n where xs[j] > xs[i] {
                slopes.append((ys[j] - ys[i]) / (xs[j] - xs[i]))
            }
        }
        guard !slopes.isEmpty else { return [] }
        let slope = median(slopes)
        let intercept = median(zip(xs, ys).map { $1 - slope * $0 })
        let residuals = zip(xs, ys).map { $1 - (slope * $0 + intercept) }

        let center = median(residuals)
        let spread = 1.4826 * median(residuals.map { abs($0 - center) })
        let threshold = 3.5 * max(spread, assumedSyncUncertainty)

        let flagged = residuals.enumerated()
            .filter { abs($0.element - center) > threshold }
            .sorted { abs($0.element - center) > abs($1.element - center) }
            .prefix(n / 5)
            .map(\.offset)
        return Set(flagged)
    }

    // MARK: - Session analysis

    /// Estimates a session's rate from all its readings, not just a pair.
    /// Returns `nil` when there are fewer than two usable readings.
    static func analyze(_ readings: [TimingReading], rejectOutliers: Bool = true) -> SessionAnalysis? {
        // A reading that isn't a real number would poison the whole regression, so it is ignored.
        let continuous = unwrap(readings.filter { $0.offset.isFinite })
        guard continuous.count >= 2 else { return nil }

        let excluded = rejectOutliers ? outlierIndices(in: continuous) : []
        let used = continuous.enumerated().filter { !excluded.contains($0.offset) }.map(\.element)
        guard let fit = fit(used), let first = used.first, let last = used.last else { return nil }

        let uncertainty = uncertainty(of: fit)
        let duration = last.time.timeIntervalSince(first.time)
        return SessionAnalysis(
            rate: fit.secondsPerDay,
            uncertainty: uncertainty,
            usedCount: used.count,
            excludedCount: excluded.count,
            duration: duration,
            residualStdDev: fit.residualStdDev,
            confidence: confidence(count: used.count, duration: duration,
                                   uncertainty: uncertainty, residualStdDev: fit.residualStdDev),
            fit: fit,
            origin: first.time,
            excludedIndices: excluded
        )
    }

    static func confidence(
        count: Int,
        duration: TimeInterval,
        uncertainty: Double,
        residualStdDev: Double?
    ) -> TimingConfidence {
        if count < 3 || duration < minimumDuration || uncertainty > maximumLowUncertainty { return .low }
        if count >= 5, duration >= highConfidenceDuration, uncertainty <= maximumHighUncertainty,
           (residualStdDev ?? 0) <= 1.0 { return .high }
        return .medium
    }

    // MARK: - Helpers

    static func median(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let mid = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[mid - 1] + sorted[mid]) / 2 : sorted[mid]
    }
}
