import Foundation

enum MaintenanceStatus: String, Sendable, Equatable {
    case good, upcoming, attention, unknown

    var title: String { loc(rawValue.titleCasedFromCamelCase) }

    var systemImage: String {
        switch self {
        case .good: "checkmark.circle"
        case .upcoming: "calendar.badge.clock"
        case .attention: "exclamationmark.triangle.fill"
        case .unknown: "questionmark.circle"
        }
    }

    /// Sort order: needs-most-attention first.
    var rank: Int {
        switch self {
        case .attention: 0
        case .upcoming: 1
        case .unknown: 2
        case .good: 3
        }
    }
}

struct MaintenanceSummary: Equatable {
    var lastService: Date?
    var nextCheckDate: Date?
    var nextCheckTitle: String?
    var waterResistanceCheck: Date?
    var timingHealth: HealthStatus
    var status: MaintenanceStatus
    var reasons: [String]
}

/// One thing to take care of on one watch.
struct CareItem: Identifiable {
    enum Kind { case measurement, timing, task(ServiceTask) }

    let watch: Watch
    let kind: Kind
    let reason: String
    var dueDate: Date?
    var isOverdue = false

    var id: String {
        switch kind {
        case .measurement: "measurement-\(watch.id)"
        case .timing: "timing-\(watch.id)"
        case .task(let task): "task-\(task.id)"
        }
    }
}

/// What the Maintenance screen lists, most urgent first.
struct CareAgenda {
    var now: [CareItem] = []
    var upcoming: [CareItem] = []
    /// Nothing recorded at all, so nothing can be said about them.
    var withoutHistory: [Watch] = []
    var upToDate: [Watch] = []
}

/// Maintenance state of a watch, from the service records, reminders and timing the user has recorded.
/// "Unknown" means nothing has been recorded, which is different from "good".
enum MaintenanceOverview {
    static let upcomingHorizonDays = 90

    @MainActor
    static func agenda(for watches: [Watch], now: Date = .now, calendar: Calendar = .current) -> CareAgenda {
        var agenda = CareAgenda()
        var measuring: [CareItem] = [], overdue: [CareItem] = [], timing: [CareItem] = []
        let horizon = calendar.date(byAdding: .day, value: upcomingHorizonDays, to: now) ?? now

        for watch in watches where watch.ownershipStatus == .owned {
            var needsSomething = false
            if watch.allTimingSessions.contains(where: { $0.status == .active }) {
                measuring.append(CareItem(watch: watch, kind: .measurement, reason: loc("Measurement in progress: take another reading")))
                needsSomething = true
            } else if let concern = WatchHealthService.assess(watch, now: now).concerns.first(where: { $0.area == .timing }) {
                timing.append(CareItem(watch: watch, kind: .timing, reason: concern.text))
                needsSomething = true
            }

            for task in watch.allServiceTasks where !task.isCompleted {
                guard let due = task.dueDate, due <= horizon else { continue }
                let relative = RelativeDateFormatter.string(from: due, relativeTo: now)
                if due < now {
                    overdue.append(CareItem(watch: watch, kind: .task(task), reason: locf("%@ · was due %@", task.title, relative), dueDate: due, isOverdue: true))
                } else {
                    agenda.upcoming.append(CareItem(watch: watch, kind: .task(task), reason: locf("%@ · due %@", task.title, relative), dueDate: due))
                }
                needsSomething = true
            }

            guard !needsSomething else { continue }
            if watch.allServiceRecords.isEmpty && watch.allServiceTasks.isEmpty {
                agenda.withoutHistory.append(watch)
            } else {
                agenda.upToDate.append(watch)
            }
        }

        let byDate: (CareItem, CareItem) -> Bool = { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
        agenda.now = measuring + overdue.sorted(by: byDate) + timing
        agenda.upcoming.sort(by: byDate)
        return agenda
    }

    @MainActor
    static func summary(for watch: Watch, now: Date = .now, calendar: Calendar = .current) -> MaintenanceSummary {
        let records = watch.allServiceRecords
        let openTasks = watch.allServiceTasks.filter { !$0.isCompleted }
        let nextTask = openTasks.filter { $0.dueDate != nil }.min { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
        let waterCheck = records.filter { $0.serviceType == .waterResistanceTest || $0.waterResistanceTested }.map(\.date).max()
        let health = WatchHealthService.assess(watch, now: now)
        let horizon = calendar.date(byAdding: .day, value: upcomingHorizonDays, to: now) ?? now

        var reasons: [String] = []
        let overdue = openTasks.filter { ($0.dueDate ?? .distantFuture) < now }
        let upcoming = openTasks.filter { guard let due = $0.dueDate else { return false }; return due >= now && due <= horizon }
        for task in overdue { reasons.append(locf("%@ is overdue.", task.title)) }
        for task in upcoming { reasons.append(locf("%@ is due %@.", task.title, RelativeDateFormatter.string(from: task.dueDate ?? now, relativeTo: now))) }
        let timingConcerns = health.concerns.filter { $0.area == .timing }
        reasons += timingConcerns.map(\.text)

        let status: MaintenanceStatus
        if !overdue.isEmpty || !timingConcerns.isEmpty {
            status = .attention
        } else if !upcoming.isEmpty {
            status = .upcoming
        } else if records.isEmpty && openTasks.isEmpty {
            status = .unknown
            reasons.append(loc("No service history or reminders recorded."))
        } else {
            status = .good
        }

        return MaintenanceSummary(
            lastService: watch.lastServiceDate,
            nextCheckDate: nextTask?.dueDate,
            nextCheckTitle: nextTask?.title,
            waterResistanceCheck: waterCheck,
            timingHealth: health.status,
            status: status,
            reasons: reasons
        )
    }
}
