import Foundation

struct AttentionItem: Identifiable, Hashable {
    enum Kind: Hashable {
        case timingInProgress, serviceOverdue, serviceDue, dreamTarget, timingChange, staleValuation, missingValuation, noServiceHistory
    }

    var watchID: UUID
    var kind: Kind
    /// The whole sentence, naming the watch.
    var message: String
    /// The same, short and without the watch name, for rows that already show it.
    var reason: String

    var id: String { "\(watchID)-\(kind)-\(message)" }
}

/// Things worth a collector's attention, derived only from data the app holds.
/// Timing and health signals join in later phases.
@MainActor
enum AttentionService {
    static func items(
        for watches: [Watch],
        now: Date = .now,
        calendar: Calendar = .current,
        horizonDays: Int = 90,
        noHistoryAfterYears: Int = 5,
        nearTargetFraction: Double = 0.05
    ) -> [AttentionItem] {
        var measuring: [AttentionItem] = []
        var overdue: [(Date, AttentionItem)] = []
        var due: [(Date, AttentionItem)] = []
        var rateChanges: [AttentionItem] = []
        var others: [AttentionItem] = []
        let horizon = calendar.date(byAdding: .day, value: horizonDays, to: now) ?? now

        for watch in watches where watch.ownershipStatus == .owned {
            if watch.allTimingSessions.contains(where: { $0.status == .active }) {
                measuring.append(AttentionItem(
                    watchID: watch.id, kind: .timingInProgress,
                    message: locf("%@ has a measurement in progress.", watch.displayName),
                    reason: loc("Measurement in progress: take another reading")
                ))
            }

            if let task = watch.nextDueTask, let dueDate = task.dueDate, dueDate <= horizon {
                let relative = RelativeDateFormatter.string(from: dueDate, relativeTo: now)
                if dueDate < now {
                    overdue.append((dueDate, AttentionItem(
                        watchID: watch.id, kind: .serviceOverdue,
                        message: locf("%@ for %@ was due %@.", task.title, watch.displayName, relative),
                        reason: locf("%@ · was due %@", task.title, relative)
                    )))
                } else {
                    due.append((dueDate, AttentionItem(
                        watchID: watch.id, kind: .serviceDue,
                        message: locf("%@ for %@ is due %@.", task.title, watch.displayName, relative),
                        reason: locf("%@ · due %@", task.title, relative)
                    )))
                }
            }

            if let concern = WatchHealthService.assess(watch, now: now).concerns.first(where: { $0.area == .timing }) {
                rateChanges.append(AttentionItem(
                    watchID: watch.id, kind: .timingChange,
                    message: "\(watch.displayName): \(concern.text)",
                    reason: watch.latestTimingRate.map { locf("Check accuracy: %@", TimingRateFormatter.string(secondsPerDay: $0)) } ?? concern.text
                ))
            }

            if let latest = MarketValueService.latestEstimate(of: watch), MarketValueService.isStale(watch, now: now, calendar: calendar) {
                let relative = RelativeDateFormatter.string(from: latest.date, relativeTo: now)
                others.append(AttentionItem(
                    watchID: watch.id, kind: .staleValuation,
                    message: locf("The estimated value of %@ was last updated %@.", watch.displayName, relative),
                    reason: locf("Value last updated %@", relative)
                ))
            }

            if watch.currentEstimatedValue == nil {
                others.append(AttentionItem(
                    watchID: watch.id, kind: .missingValuation,
                    message: locf("%@ has no estimated market value.", watch.displayName),
                    reason: loc("No estimated value")
                ))
            }

            if watch.allServiceRecords.isEmpty, let start = ownershipStart(of: watch, calendar: calendar),
               let threshold = calendar.date(byAdding: .year, value: -noHistoryAfterYears, to: now),
               start <= threshold {
                others.append(AttentionItem(
                    watchID: watch.id, kind: .noServiceHistory,
                    message: locf("No service history is recorded for %@.", watch.displayName),
                    reason: loc("No service history")
                ))
            }
        }

        for watch in watches where watch.ownershipStatus == .dream {
            switch watch.dreamTargetStatus {
            case .reached:
                others.append(AttentionItem(watchID: watch.id, kind: .dreamTarget,
                                            message: locf("%@ has reached your target price.", watch.displayName),
                                            reason: loc("Reached your target price")))
            case .above(_, let fraction) where fraction <= nearTargetFraction:
                others.append(AttentionItem(watchID: watch.id, kind: .dreamTarget,
                                            message: locf("%@ is within %lld%% of your target price.", watch.displayName, Int(nearTargetFraction * 100)),
                                            reason: loc("Close to your target price")))
            default: break
            }
        }

        return measuring
            + overdue.sorted { $0.0 < $1.0 }.map(\.1)
            + rateChanges
            + due.sorted { $0.0 < $1.0 }.map(\.1)
            + others
    }

    private static func ownershipStart(of watch: Watch, calendar: Calendar) -> Date? {
        if let purchaseDate = watch.purchaseDate { return purchaseDate }
        if let year = watch.productionYear { return calendar.date(from: DateComponents(year: year)) }
        return nil
    }
}
