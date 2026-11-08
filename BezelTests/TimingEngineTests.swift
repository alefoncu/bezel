import Foundation
import Testing
@testable import Bezel

struct TimingEngineTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)   // on a minute boundary
    private func at(hours: Double) -> Date { t0.addingTimeInterval(hours * 3600) }

    /// Noise-free readings of a watch running at `rate` s/day.
    private func readings(rate: Double, hours: [Double], start: Double = 0, position: TimingPosition = .unknown) -> [TimingReading] {
        hours.map { TimingReading(time: at(hours: $0), offset: start + rate / 24 * $0, position: position) }
    }

    private func near(_ a: Double?, _ b: Double, tolerance: Double = 1e-6) -> Bool {
        guard let a else { return false }
        return abs(a - b) <= tolerance
    }

    // MARK: Offsets

    @Test func syncOffsetIsMinusSecondsIntoMinuteOrComplement() {
        let base = Date(timeIntervalSince1970: 1_800_000_000)                           // a whole minute
        #expect(near(TimingEngine.offset(atReference: base), 0))
        #expect(near(TimingEngine.offset(atReference: base.addingTimeInterval(0.4)), -0.4))      // watch behind
        #expect(near(TimingEngine.offset(atReference: base.addingTimeInterval(59.7)), 0.3))      // watch ahead
        #expect(near(TimingEngine.offset(atReference: base.addingTimeInterval(29.9)), -29.9))
        #expect(near(TimingEngine.offset(atReference: base.addingTimeInterval(30.0)), 30))
    }

    @Test func unwrapRestoresContinuousOffsets() {
        // True drift +20 s/day, offsets stored wrapped into ±30 s.
        let truth = (0..<8).map { Double($0) * 12 / 24 * 20 }                         // every 12 h
        let wrapped = truth.enumerated().map { index, value -> TimingReading in
            var v = value.truncatingRemainder(dividingBy: 60)
            if v >= 30 { v -= 60 }
            return TimingReading(time: at(hours: Double(index) * 12), offset: v)
        }
        #expect(wrapped.contains { $0.offset < 0 })                                    // it really did wrap
        let unwrapped = TimingEngine.unwrap(wrapped)
        for (reading, expected) in zip(unwrapped, truth) { #expect(near(reading.offset, expected)) }
        #expect(near(TimingEngine.analyze(wrapped)?.rate, 20, tolerance: 1e-6))
    }

    @Test func unwrapLeavesContinuousDataAlone() {
        let data = readings(rate: 3, hours: [0, 10, 30, 70])
        #expect(TimingEngine.unwrap(data) == data)
    }

    // MARK: Rate estimation

    @Test func twoMeasurementsGiveExactRateWithWideUncertainty() throws {
        let analysis = try #require(TimingEngine.analyze(readings(rate: 2.4, hours: [0, 24])))
        #expect(near(analysis.rate, 2.4))
        #expect(analysis.residualStdDev == nil)
        #expect(analysis.usedCount == 2)
        // σ√2/Δt ≈ 0.42 s/day over 24 h.
        #expect(near(analysis.uncertainty, TimingEngine.assumedSyncUncertainty * 2.0.squareRoot(), tolerance: 1e-9))
        #expect(analysis.confidence == .low)               // two points are never more than low confidence
    }

    @Test func positiveNegativeAndZeroDrift() throws {
        #expect(near(TimingEngine.analyze(readings(rate: 5.5, hours: [0, 20, 44, 68]))?.rate, 5.5))
        #expect(near(TimingEngine.analyze(readings(rate: -3.2, hours: [0, 20, 44, 68]))?.rate, -3.2))
        let zero = try #require(TimingEngine.analyze(readings(rate: 0, hours: [0, 20, 44, 68], start: 0.7)))
        #expect(near(zero.rate, 0))
    }

    @Test func irregularIntervalsRecoverTheTrueRate() throws {
        let hours = [0, 1.5, 9, 9.5, 31, 80, 80.25, 150]
        let analysis = try #require(TimingEngine.analyze(readings(rate: -1.8, hours: hours, start: 0.4)))
        #expect(near(analysis.rate, -1.8))
        #expect(analysis.usedCount == hours.count)
    }

    @Test func regressionUsesAllPointsNotJustTheEnds() throws {
        // Ends alone say +10 s/day; the middle readings say the watch actually ran at +2 s/day with one noisy end.
        let noisy = [
            TimingReading(time: at(hours: 0), offset: 0),
            TimingReading(time: at(hours: 24), offset: 2.0),
            TimingReading(time: at(hours: 48), offset: 4.1),
            TimingReading(time: at(hours: 72), offset: 5.9),
            TimingReading(time: at(hours: 96), offset: 8.2),
            TimingReading(time: at(hours: 120), offset: 12.5),
        ]
        let ends = try #require(TimingEngine.analyze([noisy[0], noisy[5]]))
        let all = try #require(TimingEngine.analyze(noisy, rejectOutliers: false))
        #expect(near(ends.rate, 2.5))
        #expect(abs(all.rate - 2.5) > 0.01)                // differs from the two-point answer
        #expect(all.residualStdDev != nil)
    }

    @Test func fitNeedsTimeSpread() {
        #expect(TimingEngine.fit([TimingReading(time: t0, offset: 1)]) == nil)
        #expect(TimingEngine.fit([TimingReading(time: t0, offset: 1), TimingReading(time: t0, offset: 2)]) == nil)
        #expect(TimingEngine.analyze([]) == nil)
    }

    @Test func unsortedInputIsSorted() throws {
        let shuffled = readings(rate: 4, hours: [48, 0, 24, 72]).shuffled()
        #expect(near(TimingEngine.analyze(shuffled)?.rate, 4))
    }

    // MARK: Outliers

    @Test func grossOutlierIsExcludedAndRateRecovered() throws {
        var data = readings(rate: 2.0, hours: [0, 12, 24, 36, 48, 60, 72])
        data[5].offset += 6                                  // a mistimed press near the end, where it pulls the slope
        let robust = try #require(TimingEngine.analyze(data))
        #expect(robust.excludedCount == 1)
        #expect(near(robust.rate, 2.0, tolerance: 1e-6))
        let naive = try #require(TimingEngine.analyze(data, rejectOutliers: false))
        #expect(abs(naive.rate - 2.0) > 0.3)
    }

    @Test func cleanDataRejectsNothing() throws {
        let noise = [0.1, -0.15, 0.2, -0.05, 0.12, -0.1, 0.08]
        let data = zip(readings(rate: 1.0, hours: [0, 12, 24, 36, 48, 60, 72]), noise).map { r, n in
            TimingReading(time: r.time, offset: r.offset + n)
        }
        #expect(TimingEngine.analyze(data)?.excludedCount == 0)
    }

    @Test func fewerThanFiveReadingsNeverRejectsAndRejectionIsCapped() throws {
        var four = readings(rate: 2, hours: [0, 24, 48, 72])
        four[2].offset += 8
        #expect(TimingEngine.analyze(four)?.excludedCount == 0)

        // Many wild points: at most a fifth are ever dropped.
        var wild = readings(rate: 0, hours: [0, 10, 20, 30, 40, 50, 60, 70, 80, 90])
        for index in [1, 3, 5, 7, 9] { wild[index].offset += Double(index) * 5 }
        #expect((TimingEngine.analyze(wild)?.excludedCount ?? 99) <= 2)
    }

    // MARK: Confidence

    @Test func shortSessionIsLowConfidenceEvenWhenPerfectlyConsistent() throws {
        let analysis = try #require(TimingEngine.analyze(readings(rate: 1.5, hours: [0, 1, 2, 3, 4, 5])))
        #expect(analysis.confidence == .low)
        #expect(analysis.uncertainty > 3 || analysis.duration < TimingEngine.minimumDuration)
    }

    @Test func longConsistentSessionIsHighConfidence() throws {
        let noise = [0.1, -0.12, 0.05, -0.08, 0.1, -0.05]
        let data = zip(readings(rate: 1.7, hours: [0, 14, 38, 62, 96, 144]), noise).map { r, n in
            TimingReading(time: r.time, offset: r.offset + n)
        }
        let analysis = try #require(TimingEngine.analyze(data))
        #expect(analysis.confidence == .high)
        #expect(analysis.uncertainty <= TimingEngine.maximumHighUncertainty)
        #expect(analysis.duration == 144 * 3600)
        #expect(abs(analysis.rate - 1.7) < 0.2)
    }

    @Test func middlingSessionIsMediumConfidence() throws {
        let analysis = try #require(TimingEngine.analyze(readings(rate: 2, hours: [0, 20, 40])))
        #expect(analysis.confidence == .medium)            // 3 points over 40 h
    }

    @Test func noisyDataIsNeverHighConfidence() throws {
        let noise = [0, 2.5, -2.0, 3.0, -2.5, 2.0, -3.0]
        let data = zip(readings(rate: 1, hours: [0, 24, 48, 72, 96, 120, 144]), noise).map { r, n in
            TimingReading(time: r.time, offset: r.offset + n)
        }
        let analysis = try #require(TimingEngine.analyze(data, rejectOutliers: false))
        #expect(analysis.confidence != .high)
        #expect((analysis.residualStdDev ?? 0) > 1)
    }

    @Test func uncertaintyNeverFallsBelowSyncFloor() throws {
        // Perfect data over a short time: residuals are zero, but the method still has ±0.3 s per press.
        let fit = try #require(TimingEngine.fit(readings(rate: 1, hours: [0, 8, 16, 24])))
        #expect(fit.residualStdDev.map { $0 < 1e-9 } == true)
        let expected = TimingEngine.assumedSyncUncertainty / fit.timeSpread.squareRoot() * 86_400
        #expect(near(TimingEngine.uncertainty(of: fit), expected, tolerance: 1e-9))
    }

    // MARK: Positions

    @Test func positionRatesAreTimeWeightedPerInterval() throws {
        // Interval 1 (wrist, 24 h): +1.4 s/day. Interval 2 (dial up, 12 h): +3.2 s/day → +1.6 s. Interval 3 (crown up, 24 h): -1.1.
        let readings = [
            TimingReading(time: at(hours: 0), offset: 0, position: .unknown),
            TimingReading(time: at(hours: 24), offset: 1.4, position: .onWrist),
            TimingReading(time: at(hours: 36), offset: 1.4 + 1.6, position: .dialUp),
            TimingReading(time: at(hours: 60), offset: 3.0 - 1.1, position: .crownUp),
            TimingReading(time: at(hours: 84), offset: 1.9 + 1.4, position: .onWrist),
        ]
        let rates = TimingEngine.positionRates(sessions: [readings])
        func rate(_ p: TimingPosition) -> PositionRate? { rates.first { $0.position == p } }

        #expect(near(rate(.onWrist)?.rate, 1.4))            // two wrist intervals, both +1.4
        #expect(rate(.onWrist)?.intervalCount == 2)
        #expect(rate(.onWrist)?.observedSeconds == Optional(48.0 * 3600))
        #expect(near(rate(.dialUp)?.rate, 3.2))
        #expect(near(rate(.crownUp)?.rate, -1.1))
        #expect(rate(.unknown) == nil)
        #expect(rate(.dialUp)?.isReliable == true)           // exactly 12 h
        #expect(rate(.crownDown) == nil)
    }

    @Test func shortIntervalsAndUnknownPositionsAreIgnoredAndShortTotalsUnreliable() {
        let readings = [
            TimingReading(time: at(hours: 0), offset: 0),
            TimingReading(time: at(hours: 1), offset: 5, position: .dialUp),        // < 3 h: ignored
            TimingReading(time: at(hours: 5), offset: 5.2, position: .crownUp),     // 4 h: kept but short in total
            TimingReading(time: at(hours: 30), offset: 9, position: .unknown),      // unknown: ignored
        ]
        let rates = TimingEngine.positionRates(sessions: [readings])
        #expect(rates.map(\.position) == [.crownUp])
        #expect(rates.first?.isReliable == false)
    }

    @Test func intervalsAreNeverFormedAcrossSessions() {
        let a = [TimingReading(time: at(hours: 0), offset: 0), TimingReading(time: at(hours: 24), offset: 1, position: .onWrist)]
        let b = [TimingReading(time: at(hours: 500), offset: 40), TimingReading(time: at(hours: 524), offset: 41, position: .onWrist)]
        let rate = TimingEngine.positionRates(sessions: [a, b]).first
        #expect(rate?.intervalCount == 2)
        #expect(near(rate?.rate, 1.0))
    }

    @Test func overnightSuggestionPicksPositionNearestZeroAndNeedsEvidence() throws {
        func rate(_ p: TimingPosition, _ r: Double, hours: Double = 48, reliable: Bool = true) -> PositionRate {
            PositionRate(position: p, rate: r, uncertainty: 0.3, observedSeconds: hours * 3600, intervalCount: 3, isReliable: reliable)
        }
        let rates = [rate(.onWrist, 1.4), rate(.dialUp, 3.2), rate(.crownUp, -1.1), rate(.crownDown, 0.5)]
        let suggestion = try #require(TimingEngine.overnightSuggestion(from: rates))
        // net = 2/3·1.4 + 1/3·rest → crownUp: 0.567; crownDown: 1.1; dialUp: 2.0
        #expect(suggestion.position == .crownUp)
        #expect(near(suggestion.estimatedNetRate, 2.0 / 3.0 * 1.4 + (-1.1) / 3.0, tolerance: 1e-9))
        #expect(near(suggestion.positionRate, -1.1))
        #expect(near(suggestion.wristRate, 1.4))

        // Not enough evidence: only one resting position, no reliable wrist rate, or unreliable figures.
        #expect(TimingEngine.overnightSuggestion(from: [rate(.onWrist, 1), rate(.crownUp, -1)]) == nil)
        #expect(TimingEngine.overnightSuggestion(from: [rate(.dialUp, 1), rate(.crownUp, -1)]) == nil)
        #expect(TimingEngine.overnightSuggestion(from: [rate(.onWrist, 1), rate(.dialUp, 2, reliable: false), rate(.crownUp, -1)]) == nil)
    }

    // MARK: Averages and trends

    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func day(_ offset: Int) -> Date { now.addingTimeInterval(Double(offset) * 86_400) }
    private func sessionRate(_ daysAgo: Int, _ rate: Double, _ uncertainty: Double = 0.3) -> SessionRate {
        SessionRate(date: day(-daysAgo), rate: rate, uncertainty: uncertainty)
    }

    @Test func averagesRespectTheirWindowsAndWeightByPrecision() {
        let rates = [sessionRate(10, 2.0), sessionRate(20, 4.0), sessionRate(60, 10.0), sessionRate(300, -5.0)]
        #expect(near(TimingEngine.averageRate(of: rates, withinDays: 30, now: now), 3.0))
        #expect(near(TimingEngine.averageRate(of: rates, withinDays: 90, now: now), 16.0 / 3.0))
        #expect(TimingEngine.averageRate(of: rates, withinDays: 400, now: now) != nil)
        #expect(TimingEngine.averageRate(of: [], withinDays: 30, now: now) == nil)
        #expect(TimingEngine.averageRate(of: [sessionRate(100, 1)], withinDays: 30, now: now) == nil)

        // A precise session counts for more than a vague one.
        let weighted = TimingEngine.averageRate(of: [sessionRate(5, 1.0, 0.2), sessionRate(6, 9.0, 3.0)], withinDays: 30, now: now)
        #expect((weighted ?? 99) < 1.1)
    }

    @Test func trendDetectsMeaningfulChangeOnlyWithEnoughSessions() {
        // About +1.8 s/day before, about +5.1 s/day over the last 90 days.
        let before = [sessionRate(200, 1.7), sessionRate(160, 1.9), sessionRate(120, 1.8)]
        let after = [sessionRate(60, 5.0), sessionRate(30, 5.2), sessionRate(5, 5.1)]
        let changed = TimingEngine.trend(of: before + after, now: now)
        #expect(changed.trend == .speedingUp)
        #expect(near(changed.baselineRate, 1.8, tolerance: 0.05))
        #expect(near(changed.recentRate, 5.1, tolerance: 0.05))
        #expect(near(changed.change, 3.3, tolerance: 0.1))

        let slower = TimingEngine.trend(of: [sessionRate(200, 5.0), sessionRate(150, 5.2), sessionRate(40, 1.1), sessionRate(10, 0.9)], now: now)
        #expect(slower.trend == .slowingDown)

        #expect(TimingEngine.trend(of: before + [sessionRate(5, 5.0)], now: now).trend == .unknown)    // one recent session
        #expect(TimingEngine.trend(of: [sessionRate(60, 5), sessionRate(5, 5)], now: now).trend == .unknown) // no baseline
        #expect(TimingEngine.trend(of: [], now: now).trend == .unknown)
    }

    @Test func smallOrNoisyChangesAreNotCalledATrend() {
        let steady = [sessionRate(200, 1.8), sessionRate(150, 2.0), sessionRate(40, 2.4), sessionRate(10, 2.2)]
        #expect(TimingEngine.trend(of: steady, now: now).trend == .stable)           // +0.4 s/day: below the 2 s/day floor

        // Big nominal change, but sessions scatter widely, so it isn't distinguishable from noise.
        let scattered = [sessionRate(200, -8, 1), sessionRate(150, 12, 1), sessionRate(40, -7, 1), sessionRate(10, 13, 1)]
        #expect(TimingEngine.trend(of: scattered, now: now).trend == .stable)
    }
}
