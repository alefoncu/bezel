import Foundation

extension TimingEngine {
    static let recentWindowDays = 90
    static let baselineWindowDays = 365
    static let minimumSessionsPerWindow = 2
    /// A change smaller than this (s/day) is never called meaningful, whatever the statistics say.
    static let minimumMeaningfulChange = 2.0

    /// Inverse-variance weighted mean rate of sessions in the last `days` days, or `nil` if none.
    static func averageRate(of rates: [SessionRate], withinDays days: Int, now: Date, calendar: Calendar = .current) -> Double? {
        guard let start = calendar.date(byAdding: .day, value: -days, to: now) else { return nil }
        let window = rates.filter { $0.date > start && $0.date <= now }
        return weightedMean(window)?.mean
    }

    /// Compares recent sessions (last 90 days) with the year before. Reports a change only with at
    /// least two sessions in each window and when the change exceeds both 2 s/day and three
    /// standard errors, including the real session-to-session scatter, not just the formal error.
    static func trend(of rates: [SessionRate], now: Date, calendar: Calendar = .current) -> TrendAnalysis {
        guard let recentStart = calendar.date(byAdding: .day, value: -recentWindowDays, to: now),
              let baselineStart = calendar.date(byAdding: .day, value: -baselineWindowDays, to: recentStart)
        else { return TrendAnalysis(trend: .unknown) }

        let recent = rates.filter { $0.date > recentStart && $0.date <= now }
        let baseline = rates.filter { $0.date > baselineStart && $0.date <= recentStart }
        guard recent.count >= minimumSessionsPerWindow, baseline.count >= minimumSessionsPerWindow,
              let recentStats = weightedMean(recent), let baselineStats = weightedMean(baseline)
        else { return TrendAnalysis(trend: .unknown) }

        let change = recentStats.mean - baselineStats.mean
        let combinedError = (recentStats.standardError * recentStats.standardError
                             + baselineStats.standardError * baselineStats.standardError).squareRoot()
        let meaningful = abs(change) > max(minimumMeaningfulChange, 3 * combinedError)
        return TrendAnalysis(
            trend: meaningful ? (change > 0 ? .speedingUp : .slowingDown) : .stable,
            baselineRate: baselineStats.mean,
            recentRate: recentStats.mean,
            change: change
        )
    }

    private static func weightedMean(_ rates: [SessionRate]) -> (mean: Double, standardError: Double)? {
        guard !rates.isEmpty else { return nil }
        let weights = rates.map { 1 / max($0.uncertainty * $0.uncertainty, 0.0025) }
        let totalWeight = weights.reduce(0, +)
        let mean = zip(rates, weights).reduce(0) { $0 + $1.0.rate * $1.1 } / totalWeight
        let formalError = (1 / totalWeight).squareRoot()

        var empiricalError = 0.0
        if rates.count >= 2 {
            let plainMean = rates.map(\.rate).reduce(0, +) / Double(rates.count)
            let variance = rates.reduce(0) { $0 + ($1.rate - plainMean) * ($1.rate - plainMean) } / Double(rates.count - 1)
            empiricalError = (variance / Double(rates.count)).squareRoot()
        }
        return (mean, max(formalError, empiricalError))
    }
}
