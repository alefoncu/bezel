import Foundation
import SwiftData

struct ReminderPreferences: Sendable, Equatable {
    var isEnabled = true
    /// Days before the due date at which the notification fires.
    var leadDays = 14

    static let leadDayChoices = [0, 1, 3, 7, 14, 30]

    static var current: ReminderPreferences {
        let defaults = UserDefaults.standard
        var preferences = ReminderPreferences()
        if defaults.object(forKey: SettingsKey.remindersEnabled) != nil {
            preferences.isEnabled = defaults.bool(forKey: SettingsKey.remindersEnabled)
        }
        if defaults.object(forKey: SettingsKey.reminderLeadDays) != nil {
            preferences.leadDays = min(max(defaults.integer(forKey: SettingsKey.reminderLeadDays), 0), 365)
        }
        return preferences
    }
}

/// What happened to the notification for a reminder. The reminder itself is always saved and shown in
/// the app; this tells the UI whether the user will also be notified.
enum ReminderOutcome: Equatable {
    case scheduled(Date)
    case noDueDate
    case alreadyPast
    case disabledInSettings
    case notAuthorized
}

@MainActor
enum ReminderService {
    static let notificationHour = 9
    static let identifierPrefix = "service-task-"

    static func identifier(for task: ServiceTask) -> String { identifierPrefix + task.id.uuidString }

    /// Suggested starting points only. Intervals are the owner's call, not a manufacturer rule.
    static func suggestedMonths(for kind: ServiceTaskKind) -> Int? {
        switch kind {
        case .fullService: 60
        case .waterResistanceTest: 12
        case .warrantyExpiration: nil
        case .custom: 12
        }
    }

    static func defaultTitle(for kind: ServiceTaskKind) -> String {
        switch kind {
        case .fullService: loc("Full service")
        case .waterResistanceTest: loc("Water resistance test")
        case .warrantyExpiration: loc("Warranty expires")
        case .custom: ""
        }
    }

    // MARK: Fire date

    /// 9:00 on the day `leadDays` before the due date. If that moment has passed but the due date hasn't,
    /// the next 9:00 (or in a minute if the due date is today). `nil` once the due date is past.
    static func fireDate(dueDate: Date, leadDays: Int, now: Date, calendar: Calendar = .current) -> Date? {
        let dueDay = calendar.startOfDay(for: dueDate)
        let today = calendar.startOfDay(for: now)
        guard dueDay >= today else { return nil }

        func morning(of day: Date) -> Date { calendar.date(bySettingHour: notificationHour, minute: 0, second: 0, of: day) ?? day }

        let lead = calendar.date(byAdding: .day, value: -leadDays, to: dueDay) ?? dueDay
        let planned = morning(of: lead)
        if planned > now { return planned }

        let todayMorning = morning(of: today)
        let nextMorning = todayMorning > now ? todayMorning : morning(of: calendar.date(byAdding: .day, value: 1, to: today) ?? today)
        if nextMorning <= morning(of: dueDay) { return nextMorning }
        return dueDay == today ? now.addingTimeInterval(60) : nil
    }

    // MARK: Create / update / complete / delete

    @discardableResult
    static func create(
        kind: ServiceTaskKind,
        title: String,
        dueDate: Date?,
        repeatMonths: Int?,
        notes: String = "",
        for watch: Watch,
        in context: ModelContext,
        scheduler: any NotificationScheduling,
        preferences: ReminderPreferences = .current,
        now: Date = .now
    ) async throws -> (task: ServiceTask, outcome: ReminderOutcome) {
        let task = ServiceTask(kind: kind, title: title.nilIfBlank ?? defaultTitle(for: kind).nilIfBlank ?? loc("Reminder"), dueDate: dueDate)
        task.repeatIntervalMonths = repeatMonths.flatMap { $0 > 0 ? $0 : nil }
        task.notes = notes
        context.insert(task)
        task.watch = watch
        try context.save()
        let outcome = await schedule(task, scheduler: scheduler, preferences: preferences, mayPrompt: true, now: now)
        try context.save()
        return (task, outcome)
    }

    @discardableResult
    static func update(
        _ task: ServiceTask,
        kind: ServiceTaskKind,
        title: String,
        dueDate: Date?,
        repeatMonths: Int?,
        notes: String,
        in context: ModelContext,
        scheduler: any NotificationScheduling,
        preferences: ReminderPreferences = .current,
        now: Date = .now
    ) async throws -> ReminderOutcome {
        task.kind = kind
        task.title = title.nilIfBlank ?? defaultTitle(for: kind).nilIfBlank ?? loc("Reminder")
        task.dueDate = dueDate
        task.repeatIntervalMonths = repeatMonths.flatMap { $0 > 0 ? $0 : nil }
        task.notes = notes
        try context.save()
        let outcome = await schedule(task, scheduler: scheduler, preferences: preferences, mayPrompt: true, now: now)
        try context.save()
        return outcome
    }

    /// Marks a reminder done. If it repeats, the next one is created from the completion date.
    @discardableResult
    static func complete(
        _ task: ServiceTask,
        on date: Date = .now,
        in context: ModelContext,
        scheduler: any NotificationScheduling,
        preferences: ReminderPreferences = .current,
        now: Date = .now
    ) async throws -> ServiceTask? {
        // Completing twice (a double click, a stale list) must not spawn a second successor.
        guard !task.isCompleted else { return nil }
        task.isCompleted = true
        task.completedAt = date
        await cancelNotification(of: task, scheduler: scheduler)
        task.notificationIdentifier = nil

        var next: ServiceTask?
        if let months = task.repeatIntervalMonths, let watch = task.watch,
           let due = Calendar.current.date(byAdding: .month, value: months, to: date) {
            let created = ServiceTask(kind: task.kind, title: task.title, dueDate: due)
            created.repeatIntervalMonths = months
            created.notes = task.notes
            context.insert(created)
            created.watch = watch
            next = created
        }
        try context.save()
        if let next {
            _ = await schedule(next, scheduler: scheduler, preferences: preferences, mayPrompt: false, now: now)
            try context.save()
        }
        return next
    }

    /// Takes back `complete`: reopens the reminder and removes the successor it created.
    static func reopen(
        _ task: ServiceTask,
        removing next: ServiceTask?,
        in context: ModelContext,
        scheduler: any NotificationScheduling,
        preferences: ReminderPreferences = .current,
        now: Date = .now
    ) async throws {
        if let next { try await delete(next, in: context, scheduler: scheduler) }
        task.isCompleted = false
        task.completedAt = nil
        try context.save()
        _ = await schedule(task, scheduler: scheduler, preferences: preferences, mayPrompt: false, now: now)
        try context.save()
    }

    static func delete(_ task: ServiceTask, in context: ModelContext, scheduler: any NotificationScheduling) async throws {
        await cancelNotification(of: task, scheduler: scheduler)
        context.delete(task)
        try context.save()
    }

    // MARK: Scheduling

    /// Schedules (or reschedules) the notification for one task.
    static func schedule(
        _ task: ServiceTask,
        scheduler: any NotificationScheduling,
        preferences: ReminderPreferences,
        mayPrompt: Bool,
        now: Date = .now
    ) async -> ReminderOutcome {
        await cancelNotification(of: task, scheduler: scheduler)
        task.notificationIdentifier = nil

        guard !task.isCompleted, let due = task.dueDate else { return .noDueDate }
        guard preferences.isEnabled else { return .disabledInSettings }
        guard let fire = fireDate(dueDate: due, leadDays: preferences.leadDays, now: now) else { return .alreadyPast }

        var state = await scheduler.authorizationState()
        if state == .notDetermined, mayPrompt {
            state = ((try? await scheduler.requestAuthorization()) ?? false) ? .authorized : .denied
        }
        guard state == .authorized else { return .notAuthorized }

        let watchName = task.watch?.displayName ?? loc("your watch")
        let notification = ReminderNotification(
            id: identifier(for: task),
            title: loc("Service reminder"),
            body: locf("%@ for %@ is due on %@.", task.title, watchName, due.formatted(date: .long, time: .omitted)),
            fireDate: fire
        )
        do {
            try await scheduler.schedule(notification)
            task.notificationIdentifier = notification.id
            return .scheduled(fire)
        } catch {
            return .notAuthorized
        }
    }

    /// Brings the system's pending notifications in line with the open reminders: removes stale ones,
    /// adds missing ones. Never shows a permission prompt.
    static func syncAll(
        in context: ModelContext,
        scheduler: any NotificationScheduling,
        preferences: ReminderPreferences = .current,
        now: Date = .now
    ) async {
        let tasks = (try? context.fetch(FetchDescriptor<ServiceTask>())) ?? []
        // Only watches you still own get reminders; archived or sold watches go quiet (and wake up on restore).
        let open = tasks.filter { !$0.isCompleted && $0.dueDate != nil && $0.watch?.ownershipStatus == .owned }
        let pending = await scheduler.pendingIdentifiers().filter { $0.hasPrefix(identifierPrefix) }

        guard preferences.isEnabled else {
            await scheduler.cancel(identifiers: Array(pending))
            for task in tasks { task.notificationIdentifier = nil }
            try? context.save()
            return
        }

        let wanted = Set(open.map(identifier(for:)))
        await scheduler.cancel(identifiers: Array(pending.subtracting(wanted)))
        for task in open {
            _ = await schedule(task, scheduler: scheduler, preferences: preferences, mayPrompt: false, now: now)
        }
        try? context.save()
    }

    /// Notification identifiers of every reminder belonging to these watches, for cleaning up before deletion.
    static func notificationIdentifiers(for watches: [Watch]) -> [String] {
        watches.flatMap { $0.allServiceTasks.map(identifier(for:)) }
    }

    private static func cancelNotification(of task: ServiceTask, scheduler: any NotificationScheduling) async {
        await scheduler.cancel(identifiers: [identifier(for: task)])
    }
}
