import Foundation
import Testing
@testable import Bezel

struct WatchHealthTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func input(
        rate: Double? = 1.7, spread: Double? = 0.3, trend: TimingTrend = .stable, sessions: Bool = true,
        serviceMonthsAgo: Int? = 38, overdue: [String] = []
    ) -> HealthInput {
        HealthInput(
            latestRate: rate, residualStdDev: spread, trend: trend, hasTimingSessions: sessions,
            lastServiceDate: serviceMonthsAgo.flatMap { Calendar.current.date(byAdding: .month, value: -$0, to: now) },
            overdueTaskTitles: overdue, now: now
        )
    }

    @Test func goodDataIsExcellentAndExplainsWhy() {
        let assessment = WatchHealthService.assess(input())
        #expect(assessment.status == .excellent)
        let text = assessment.reasons.map(\.text).joined(separator: " | ")
        #expect(text.contains(TimingRateFormatter.string(secondsPerDay: 1.7)))
        #expect(text.contains("stable"))
        #expect(text.contains("No unusual timing trend"))
        #expect(text.contains("\((38.0 / 12).formatted(.number.precision(.fractionLength(1)))) years ago"))
        #expect(assessment.concerns.isEmpty)
    }

    @Test func accuracyBandsAreExcellentGoodAttention() {
        #expect(WatchHealthService.assess(input(rate: -6.0)).status == .excellent)
        #expect(WatchHealthService.assess(input(rate: 6.1)).status == .good)
        #expect(WatchHealthService.assess(input(rate: -15.0)).status == .good)
        let off = WatchHealthService.assess(input(rate: 15.1))
        #expect(off.status == .attention)
        #expect(off.concerns.first?.area == .timing)
    }

    @Test func scatterDowngradesExcellentButNotBelowGood() {
        let noisy = WatchHealthService.assess(input(rate: 2, spread: 2.5))
        #expect(noisy.status == .good)
        #expect(noisy.reasons.contains { $0.text.contains("less certain") })
        #expect(WatchHealthService.assess(input(rate: 10, spread: 2.5)).status == .good)
    }

    @Test func trendAwayFromZeroNeedsAttentionButTrendTowardZeroDoesNot() {
        let away = WatchHealthService.assess(input(rate: 5.1, trend: .speedingUp))
        #expect(away.status == .attention)
        #expect(away.concerns.contains { $0.text.contains("Consider checking the watch if the trend continues") })

        let awayNegative = WatchHealthService.assess(input(rate: -5.1, trend: .slowingDown))
        #expect(awayNegative.status == .attention)

        let toward = WatchHealthService.assess(input(rate: 1.0, trend: .slowingDown))
        #expect(toward.status == .excellent)
        #expect(toward.reasons.contains { $0.text.contains("closer to zero") })
    }

    @Test func noUsableTimingIsUnknownNotGood() {
        let never = WatchHealthService.assess(input(rate: nil, spread: nil, trend: .unknown, sessions: false))
        #expect(never.status == .unknown)
        #expect(never.reasons.contains { $0.text.contains("No timing measurements") })

        let tooShort = WatchHealthService.assess(input(rate: nil, spread: nil, trend: .unknown, sessions: true))
        #expect(tooShort.status == .unknown)
        #expect(tooShort.reasons.contains { $0.text.contains("too short") })
    }

    @Test func overdueRemindersAreAConcernAndServiceAgeAloneIsNot() {
        let overdue = WatchHealthService.assess(input(overdue: ["Full service"]))
        #expect(overdue.status == .attention)
        #expect(overdue.concerns.first?.area == .service)

        let old = WatchHealthService.assess(input(serviceMonthsAgo: 200))
        #expect(old.status == .excellent)                          // age is information, not a verdict
        #expect(old.reasons.contains { $0.text.contains("years ago") })
        #expect(WatchHealthService.assess(input(serviceMonthsAgo: nil)).reasons.contains { $0.text == "No service history recorded." })
    }

    @Test func serviceAgeWording() {
        func age(_ months: Int) -> String {
            let date = Calendar.current.date(byAdding: .month, value: -months, to: now) ?? now
            return WatchHealthService.serviceAge(since: date, now: now)
        }
        #expect(age(0) == "this month")
        #expect(age(1) == "1 month ago")
        #expect(age(18) == "18 months ago")
        #expect(age(30).hasSuffix("years ago"))
    }

    @Test func statusesNeverRelyOnColourAlone() {
        let symbols = Set([HealthStatus.excellent, .good, .attention, .unknown].map(\.systemImage))
        #expect(symbols.count == 4)
    }
}
