import Foundation

struct AttentionItem: Identifiable, Hashable {
    enum Kind: Hashable {
        case serviceOverdue, serviceDue, dreamTarget, timingChange, staleValuation, missingValuation, noServiceHistory
    }

    var watchID: UUID
    var kind: Kind
    var message: String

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
        var overdue: [(Date, AttentionItem)] = []
        var due: [(Date, AttentionItem)] = []
        var others: [AttentionItem] = []
        let horizon = calendar.date(byAdding: .day, value: horizonDays, to: now) ?? now

        for watch in watches where watch.ownershipStatus == .owned {
            if let task = watch.nextDueTask, let dueDate = task.dueDate, dueDate <= horizon {
                let relative = RelativeDateFormatter.string(from: dueDate, relativeTo: now)
                if dueDate < now {
                    overdue.append((dueDate, AttentionItem(
                        watchID: watch.id, kind: .serviceOverdue,
                        message: "\(task.title) for \(watch.displayName) was due \(relative)."
                    )))
                } else {
                    due.append((dueDate, AttentionItem(
                        watchID: watch.id, kind: .serviceDue,
                        message: "\(task.title) for \(watch.displayName) is due \(relative)."
                    )))
                }
            }

            if let concern = WatchHealthService.assess(watch, now: now).concerns.first(where: { $0.area == .timing }) {
                others.append(AttentionItem(
                    watchID: watch.id, kind: .timingChange,
                    message: "\(watch.displayName): \(concern.text)"
                ))
            }

            if let latest = MarketValueService.latestEstimate(of: watch), MarketValueService.isStale(watch, now: now, calendar: calendar) {
                let relative = RelativeDateFormatter.string(from: latest.date, relativeTo: now)
                others.append(AttentionItem(
                    watchID: watch.id, kind: .staleValuation,
                    message: "The estimated value of \(watch.displayName) was last updated \(relative)."
                ))
            }

            if watch.currentEstimatedValue == nil {
                others.append(AttentionItem(
                    watchID: watch.id, kind: .missingValuation,
                    message: "\(watch.displayName) has no estimated market value."
                ))
            }

            if watch.allServiceRecords.isEmpty, let start = ownershipStart(of: watch, calendar: calendar),
               let threshold = calendar.date(byAdding: .year, value: -noHistoryAfterYears, to: now),
               start <= threshold {
                others.append(AttentionItem(
                    watchID: watch.id, kind: .noServiceHistory,
                    message: "No service history is recorded for \(watch.displayName)."
                ))
            }
        }

        for watch in watches where watch.ownershipStatus == .dream {
            switch watch.dreamTargetStatus {
            case .reached:
                others.append(AttentionItem(watchID: watch.id, kind: .dreamTarget,
                                            message: "\(watch.displayName) has reached your target price."))
            case .above(_, let fraction) where fraction <= nearTargetFraction:
                others.append(AttentionItem(watchID: watch.id, kind: .dreamTarget,
                                            message: "\(watch.displayName) is within \(Int(nearTargetFraction * 100))% of your target price."))
            default: break
            }
        }

        return overdue.sorted { $0.0 < $1.0 }.map(\.1)
            + due.sorted { $0.0 < $1.0 }.map(\.1)
            + others
    }

    private static func ownershipStart(of watch: Watch, calendar: Calendar) -> Date? {
        if let purchaseDate = watch.purchaseDate { return purchaseDate }
        if let year = watch.productionYear { return calendar.date(from: DateComponents(year: year)) }
        return nil
    }
}
