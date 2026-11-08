import Foundation

enum HealthStatus: String, Sendable, Equatable {
    case excellent, good, attention, unknown

    var title: String { loc(rawValue.titleCasedFromCamelCase) }

    /// Status is never conveyed by colour alone: each status has its own symbol and word.
    var systemImage: String {
        switch self {
        case .excellent: "checkmark.circle.fill"
        case .good: "checkmark.circle"
        case .attention: "exclamationmark.triangle.fill"
        case .unknown: "questionmark.circle"
        }
    }
}

struct HealthReason: Sendable, Equatable {
    enum Tone: Sendable { case positive, neutral, concern }
    enum Area: Sendable { case timing, service }

    var tone: Tone
    var area: Area
    var text: String
}

struct HealthAssessment: Sendable, Equatable {
    var status: HealthStatus
    /// Every status comes with its reasons: there is no unexplained score.
    var reasons: [HealthReason]

    var concerns: [HealthReason] { reasons.filter { $0.tone == .concern } }
}

struct HealthInput: Sendable {
    /// Rate of the latest session that is long enough to trust (medium confidence or better).
    var latestRate: Double?
    var residualStdDev: Double?
    var trend: TimingTrend
    /// Whether any session exists at all, to tell "too short" from "never measured".
    var hasTimingSessions: Bool
    var lastServiceDate: Date?
    /// User-set reminders that are past due.
    var overdueTaskTitles: [String]
    var now: Date
}

/// Interprets the data the app holds. It only reports what that data supports: timing and
/// user-recorded service information. It never diagnoses a cause (magnetisation, lubrication,
/// water ingress): a rate or a trend is a prompt to look, not a finding.
enum WatchHealthService {
    /// |rate| up to this is "excellent". These bands are deliberately plain, not manufacturer specs.
    static let excellentLimit = 6.0
    static let goodLimit = 15.0
    /// Scatter (seconds) above which the rate is treated as less reliable.
    static let instabilityThreshold = 1.5

    static func assess(_ input: HealthInput, calendar: Calendar = .current) -> HealthAssessment {
        var reasons: [HealthReason] = []
        var status: HealthStatus = .unknown

        if let rate = input.latestRate {
            let magnitude = abs(rate)
            let rateText = TimingRateFormatter.string(secondsPerDay: rate)
            if magnitude <= excellentLimit {
                status = .excellent
                reasons.append(.init(tone: .positive, area: .timing, text: String(format: loc("Accuracy is within ±%lld s/day. Last measured: %@."), Int(excellentLimit), rateText)))
            } else if magnitude <= goodLimit {
                status = .good
                reasons.append(.init(tone: .neutral, area: .timing, text: String(format: loc("Last measured: %@, within ±%lld s/day."), rateText, Int(goodLimit))))
            } else {
                status = .attention
                reasons.append(.init(tone: .concern, area: .timing, text: String(format: loc("Last measured: %@, more than %lld s/day from the right time."), rateText, Int(goodLimit))))
            }

            if let spread = input.residualStdDev {
                if spread > instabilityThreshold {
                    if status == .excellent { status = .good }
                    reasons.append(.init(tone: .concern, area: .timing, text: String(format: loc("Measurements vary by about %@ s, so the rate is less certain."), spread.formatted(.number.precision(.fractionLength(1))))))
                } else {
                    reasons.append(.init(tone: .positive, area: .timing, text: loc("Accuracy is stable across measurements.")))
                }
            }

            switch input.trend {
            case .stable:
                reasons.append(.init(tone: .positive, area: .timing, text: loc("No unusual timing trend detected.")))
            case .speedingUp, .slowingDown:
                let awayFromZero = (input.trend == .speedingUp && rate > 0) || (input.trend == .slowingDown && rate < 0)
                if awayFromZero {
                    status = .attention
                    reasons.append(.init(tone: .concern, area: .timing, text: loc("Timing behavior has changed noticeably over the last 90 days. Consider checking the watch if the trend continues.")))
                } else {
                    reasons.append(.init(tone: .neutral, area: .timing, text: loc("Timing has moved closer to zero over the last 90 days.")))
                }
            case .unknown:
                break
            }
        } else if input.hasTimingSessions {
            reasons.append(.init(tone: .neutral, area: .timing, text: loc("Timing sessions so far are too short to judge accuracy. Measure over at least a day.")))
        } else {
            reasons.append(.init(tone: .neutral, area: .timing, text: loc("No timing measurements yet.")))
        }

        if let service = input.lastServiceDate {
            reasons.append(.init(tone: .neutral, area: .service, text: String(format: loc("Last service %@."), serviceAge(since: service, now: input.now, calendar: calendar))))
        } else {
            reasons.append(.init(tone: .neutral, area: .service, text: loc("No service history recorded.")))
        }

        if !input.overdueTaskTitles.isEmpty {
            status = .attention
            for title in input.overdueTaskTitles {
                reasons.append(.init(tone: .concern, area: .service, text: String(format: loc("%@ is overdue."), title)))
            }
        }

        return HealthAssessment(status: status, reasons: reasons)
    }

    /// "8 months ago" under two years, then "3.2 years ago".
    static func serviceAge(since date: Date, now: Date, calendar: Calendar = .current) -> String {
        let months = calendar.dateComponents([.month], from: date, to: now).month ?? 0
        if months < 1 { return loc("this month") }
        if months < 24 { return String(format: loc(months == 1 ? "%lld month ago" : "%lld months ago"), months) }
        let years = Double(months) / 12
        return String(format: loc("%@ years ago"), years.formatted(.number.precision(.fractionLength(1))))
    }

    // MARK: From a watch (uses cached session results, so it is cheap enough for lists)

    @MainActor
    static func input(for watch: Watch, now: Date = .now) -> HealthInput {
        let sessions = watch.allTimingSessions.filter { $0.status != .cancelled }
        let usable = sessions
            .filter { $0.calculatedRateSecondsPerDay != nil && $0.confidenceLevel != .low }
            .max { $0.startDate < $1.startDate }
        let overdue = watch.allServiceTasks
            .filter { !$0.isCompleted && ($0.dueDate ?? .distantFuture) < now }
            .map(\.title)
        return HealthInput(
            latestRate: usable?.calculatedRateSecondsPerDay,
            residualStdDev: usable?.standardDeviation,
            trend: usable?.trend ?? .unknown,
            hasTimingSessions: !sessions.isEmpty,
            lastServiceDate: watch.lastServiceDate,
            overdueTaskTitles: overdue,
            now: now
        )
    }

    @MainActor
    static func assess(_ watch: Watch, now: Date = .now) -> HealthAssessment {
        assess(input(for: watch, now: now))
    }
}
