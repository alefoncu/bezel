import Foundation
import SwiftData
import Testing
@testable import Bezel

/// Records what would be scheduled, without touching the system.
actor FakeScheduler: NotificationScheduling {
    var state: NotificationAuthorization
    var allowOnPrompt: Bool
    private(set) var scheduled: [String: ReminderNotification] = [:]
    private(set) var promptCount = 0

    init(state: NotificationAuthorization = .authorized, allowOnPrompt: Bool = true) {
        self.state = state
        self.allowOnPrompt = allowOnPrompt
    }

    func authorizationState() async -> NotificationAuthorization { state }
    func requestAuthorization() async throws -> Bool {
        promptCount += 1
        state = allowOnPrompt ? .authorized : .denied
        return allowOnPrompt
    }
    func schedule(_ notification: ReminderNotification) async throws { scheduled[notification.id] = notification }
    func cancel(identifiers: [String]) async { for id in identifiers { scheduled[id] = nil } }
    func pendingIdentifiers() async -> Set<String> { Set(scheduled.keys) }
    func seed(_ id: String) { scheduled[id] = ReminderNotification(id: id, title: "x", body: "x", fireDate: .distantFuture) }
}

@MainActor
struct MaintenanceTests {
    private let calendar = Calendar(identifier: .gregorian)
    /// Noon on 15 Jun 2027, local time zone.
    private var now: Date { calendar.date(from: DateComponents(year: 2027, month: 6, day: 15, hour: 12)) ?? .now }
    private func day(_ offset: Int, hour: Int = 0) -> Date {
        let base = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) ?? now
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: base) ?? base
    }

    private func makeWatch(_ context: ModelContext, name: String = "Submariner") throws -> Watch {
        var draft = WatchDraft(currency: "EUR")
        draft.brand = "Rolex"; draft.model = name
        return try WatchEditor.create(from: draft, in: context)
    }

    private func prefs(enabled: Bool = true, lead: Int = 14) -> ReminderPreferences {
        ReminderPreferences(isEnabled: enabled, leadDays: lead)
    }

    // MARK: Fire date

    @Test func fireDateIsMorningOfLeadDay() {
        let fire = ReminderService.fireDate(dueDate: day(60), leadDays: 14, now: now, calendar: calendar)
        #expect(fire == day(46, hour: 9))
        #expect(ReminderService.fireDate(dueDate: day(60), leadDays: 0, now: now, calendar: calendar) == day(60, hour: 9))
    }

    @Test func fireDateWhenLeadPointHasPassed() {
        // Due in 5 days, 14 days' notice wanted: remind at the next 9:00 (tomorrow, since it's already noon).
        #expect(ReminderService.fireDate(dueDate: day(5), leadDays: 14, now: now, calendar: calendar) == day(1, hour: 9))
        // Due tomorrow: tomorrow morning is still on time.
        #expect(ReminderService.fireDate(dueDate: day(1), leadDays: 14, now: now, calendar: calendar) == day(1, hour: 9))
        // Due today and 9:00 has passed: a minute from now.
        #expect(ReminderService.fireDate(dueDate: day(0), leadDays: 14, now: now, calendar: calendar) == now.addingTimeInterval(60))
        // Due yesterday: nothing to schedule.
        #expect(ReminderService.fireDate(dueDate: day(-1), leadDays: 14, now: now, calendar: calendar) == nil)
    }

    // MARK: Reminders

    @Test func creatingAReminderSchedulesTheNotification() async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let scheduler = FakeScheduler()

        let (task, outcome) = try await ReminderService.create(
            kind: .waterResistanceTest, title: "", dueDate: day(60), repeatMonths: 12, for: watch,
            in: context, scheduler: scheduler, preferences: prefs(), now: now)
        #expect(task.title == "Water resistance test")
        #expect(outcome == .scheduled(day(46, hour: 9)))
        #expect(task.notificationIdentifier == ReminderService.identifier(for: task))
        let note = try #require(await scheduler.scheduled[ReminderService.identifier(for: task)])
        #expect(note.body.contains("Water resistance test for Rolex Submariner is due on"))
        #expect(note.fireDate == day(46, hour: 9))
    }

    @Test func permissionPromptAndDenial() async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)

        let askFirst = FakeScheduler(state: .notDetermined, allowOnPrompt: true)
        let allowed = try await ReminderService.create(kind: .custom, title: "Strap check", dueDate: day(30), repeatMonths: nil,
                                                       for: watch, in: context, scheduler: askFirst, preferences: prefs(), now: now)
        #expect(await askFirst.promptCount == 1)
        if case .scheduled = allowed.outcome {} else { Issue.record("expected scheduled, got \(allowed.outcome)") }

        let refuse = FakeScheduler(state: .notDetermined, allowOnPrompt: false)
        let refused = try await ReminderService.create(kind: .custom, title: "Another", dueDate: day(30), repeatMonths: nil,
                                                       for: watch, in: context, scheduler: refuse, preferences: prefs(), now: now)
        #expect(refused.outcome == .notAuthorized)
        #expect(refused.task.notificationIdentifier == nil)              // saved, but not scheduled
        #expect(watch.allServiceTasks.count == 2)

        let denied = FakeScheduler(state: .denied)
        let blocked = try await ReminderService.create(kind: .custom, title: "Third", dueDate: day(30), repeatMonths: nil,
                                                       for: watch, in: context, scheduler: denied, preferences: prefs(), now: now)
        #expect(blocked.outcome == .notAuthorized)
        #expect(await denied.promptCount == 0)                           // never re-prompts after a denial
    }

    @Test func otherOutcomes() async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let scheduler = FakeScheduler()
        let off = try await ReminderService.create(kind: .custom, title: "A", dueDate: day(30), repeatMonths: nil, for: watch,
                                                   in: context, scheduler: scheduler, preferences: prefs(enabled: false), now: now)
        #expect(off.outcome == .disabledInSettings)
        let past = try await ReminderService.create(kind: .custom, title: "B", dueDate: day(-3), repeatMonths: nil, for: watch,
                                                    in: context, scheduler: scheduler, preferences: prefs(), now: now)
        #expect(past.outcome == .alreadyPast)
        let none = try await ReminderService.create(kind: .custom, title: "C", dueDate: nil, repeatMonths: nil, for: watch,
                                                    in: context, scheduler: scheduler, preferences: prefs(), now: now)
        #expect(none.outcome == .noDueDate)
        #expect(await scheduler.scheduled.isEmpty)
    }

    @Test func completingARepeatingReminderCreatesTheNext() async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let scheduler = FakeScheduler()
        let (task, _) = try await ReminderService.create(kind: .waterResistanceTest, title: "", dueDate: day(20), repeatMonths: 12,
                                                         for: watch, in: context, scheduler: scheduler, preferences: prefs(), now: now)
        let oldID = ReminderService.identifier(for: task)

        let next = try #require(try await ReminderService.complete(task, on: day(0), in: context, scheduler: scheduler,
                                                                   preferences: prefs(), now: now))
        #expect(task.isCompleted && task.completedAt == day(0) && task.notificationIdentifier == nil)
        #expect(await scheduler.scheduled[oldID] == nil)
        #expect(next.kind == .waterResistanceTest && next.repeatIntervalMonths == 12)
        #expect(next.dueDate == calendar.date(byAdding: .month, value: 12, to: day(0)))
        #expect(await scheduler.scheduled[ReminderService.identifier(for: next)] != nil)

        // Non-repeating: just completes.
        let (once, _) = try await ReminderService.create(kind: .custom, title: "One-off", dueDate: day(20), repeatMonths: nil,
                                                         for: watch, in: context, scheduler: scheduler, preferences: prefs(), now: now)
        #expect(try await ReminderService.complete(once, in: context, scheduler: scheduler, preferences: prefs(), now: now) == nil)
    }

    @Test func updatingAndDeletingKeepNotificationsInStep() async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let scheduler = FakeScheduler()
        let (task, _) = try await ReminderService.create(kind: .fullService, title: "Full service", dueDate: day(100), repeatMonths: nil,
                                                         for: watch, in: context, scheduler: scheduler, preferences: prefs(), now: now)
        let id = ReminderService.identifier(for: task)

        let outcome = try await ReminderService.update(task, kind: .fullService, title: "Full service at AD", dueDate: day(40), repeatMonths: 60,
                                                       notes: "", in: context, scheduler: scheduler, preferences: prefs(), now: now)
        #expect(outcome == .scheduled(day(26, hour: 9)))
        #expect(await scheduler.scheduled[id]?.fireDate == day(26, hour: 9))
        #expect(await scheduler.scheduled[id]?.body.contains("Full service at AD") == true)
        #expect(task.repeatIntervalMonths == 60)

        try await ReminderService.delete(task, in: context, scheduler: scheduler)
        #expect(await scheduler.scheduled[id] == nil)
        #expect(watch.allServiceTasks.isEmpty)
    }

    @Test func syncAllReconcilesPendingNotifications() async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let scheduler = FakeScheduler()
        let open = ServiceTask(kind: .fullService, title: "Full service", dueDate: day(90)); context.insert(open); open.watch = watch
        let done = ServiceTask(kind: .custom, title: "Done", dueDate: day(90)); done.isCompleted = true; context.insert(done); done.watch = watch
        let overdue = ServiceTask(kind: .custom, title: "Old", dueDate: day(-10)); context.insert(overdue); overdue.watch = watch
        try context.save()
        await scheduler.seed(ReminderService.identifierPrefix + "stale")
        await scheduler.seed("unrelated-app-notification")

        await ReminderService.syncAll(in: context, scheduler: scheduler, preferences: prefs(), now: now)
        let pending = await scheduler.pendingIdentifiers()
        #expect(pending.contains(ReminderService.identifier(for: open)))
        #expect(!pending.contains(ReminderService.identifierPrefix + "stale"))   // stale reminder notification removed
        #expect(pending.contains("unrelated-app-notification"))                  // other notifications untouched
        #expect(!pending.contains(ReminderService.identifier(for: done)))
        #expect(!pending.contains(ReminderService.identifier(for: overdue)))

        await ReminderService.syncAll(in: context, scheduler: scheduler, preferences: prefs(enabled: false), now: now)
        #expect(await scheduler.pendingIdentifiers() == ["unrelated-app-notification"])
        #expect(open.notificationIdentifier == nil)

        // Without permission, sync schedules nothing and never prompts.
        let denied = FakeScheduler(state: .notDetermined)
        await ReminderService.syncAll(in: context, scheduler: denied, preferences: prefs(), now: now)
        let deniedPrompts = await denied.promptCount
        let deniedScheduled = await denied.scheduled
        #expect(deniedPrompts == 0 && deniedScheduled.isEmpty)
    }

    // MARK: Service records

    @Test func savingARecordValidatesAndParsesParts() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        var draft = ServiceRecordDraft(currency: "EUR")
        draft.date = day(-30); draft.serviceType = .fullService; draft.serviceProvider = " Rolex Service Centre "
        draft.cost = 850; draft.partsText = "Mainspring\nCrystal, Gasket\n\n"; draft.movementServiced = true
        draft.hasWarranty = true; draft.warrantyExpiration = day(700)

        let record = try ServiceRecordEditor.save(draft, for: watch, in: context, now: now)
        #expect(record.serviceProvider == "Rolex Service Centre")
        #expect(record.partsReplaced == ["Mainspring", "Crystal", "Gasket"])
        #expect(record.warrantyExpiration == day(700))
        #expect(watch.allServiceRecords.count == 1)

        var future = draft; future.date = day(10)
        #expect(throws: ServiceRecordError.self) { try ServiceRecordEditor.save(future, for: watch, in: context, now: now) }
        var negative = draft; negative.cost = -5
        #expect(throws: ServiceRecordError.self) { try ServiceRecordEditor.save(negative, for: watch, in: context, now: now) }
        #expect(watch.allServiceRecords.count == 1)

        // Editing updates in place and can clear the warranty.
        var edit = ServiceRecordDraft(record: record)
        edit.hasWarranty = false; edit.cost = 900
        let edited = try ServiceRecordEditor.save(edit, for: watch, existing: record, in: context, now: now)
        #expect(edited === record && record.cost == 900 && record.warrantyExpiration == nil)
        #expect(watch.allServiceRecords.count == 1)

        try ServiceRecordEditor.delete(record, in: context)
        #expect(watch.allServiceRecords.isEmpty)
    }

    @Test func recordsMatchTheRemindersTheyComplete() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let full = ServiceTask(kind: .fullService, title: "Full service", dueDate: day(30)); context.insert(full); full.watch = watch
        let water = ServiceTask(kind: .waterResistanceTest, title: "Water", dueDate: day(30)); context.insert(water); water.watch = watch
        let custom = ServiceTask(kind: .custom, title: "Custom", dueDate: day(30)); context.insert(custom); custom.watch = watch

        var draft = ServiceRecordDraft(currency: "EUR")
        draft.serviceType = .fullService
        #expect(ServiceRecordEditor.matchingOpenReminders(for: draft, on: watch) == [full])      // a full service isn't automatically a water test
        draft.waterResistanceTested = true
        #expect(Set(ServiceRecordEditor.matchingOpenReminders(for: draft, on: watch).map(\.title)) == ["Full service", "Water"])
        draft.serviceType = .polishing; draft.waterResistanceTested = false
        #expect(ServiceRecordEditor.matchingOpenReminders(for: draft, on: watch).isEmpty)
    }

    // MARK: Care agenda

    @Test func agendaListsOverdueThenUpcomingAndFoldsTheRest() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        func watch(_ model: String) -> Watch {
            let watch = Watch(brand: "Brand", model: model)
            context.insert(watch)
            return watch
        }
        func task(_ title: String, dueInDays days: Int, on watch: Watch) {
            let task = ServiceTask(kind: .custom, title: title, dueDate: Calendar.current.date(byAdding: .day, value: days, to: .now))
            context.insert(task)
            task.watch = watch
        }
        let late = watch("Late"), soon = watch("Soon"), far = watch("Far")
        _ = watch("Blank")
        task("Battery", dueInDays: -3, on: late)
        task("Gaskets", dueInDays: 30, on: soon)
        task("Service", dueInDays: 400, on: far)
        try context.save()

        let agenda = MaintenanceOverview.agenda(for: try context.fetch(FetchDescriptor<Watch>()))
        #expect(agenda.now.map(\.watch.model) == ["Late"])
        #expect(agenda.now.first?.isOverdue == true)
        #expect(agenda.upcoming.map(\.watch.model) == ["Soon"])
        #expect(agenda.upToDate.map(\.model) == ["Far"])
        #expect(agenda.withoutHistory.map(\.model) == ["Blank"])
    }

    @Test func reopeningARepeatingReminderRemovesItsSuccessor() async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = Watch(brand: "Brand", model: "Model")
        context.insert(watch)
        let task = ServiceTask(kind: .custom, title: "Battery", dueDate: .now)
        task.repeatIntervalMonths = 12
        context.insert(task)
        task.watch = watch
        try context.save()
        let scheduler = FakeScheduler()

        let next = try await ReminderService.complete(task, in: context, scheduler: scheduler)
        #expect(next != nil)
        try await ReminderService.reopen(task, removing: next, in: context, scheduler: scheduler)

        #expect(!task.isCompleted && task.completedAt == nil)
        #expect(try context.fetch(FetchDescriptor<ServiceTask>()).map(\.id) == [task.id])
    }

    // MARK: Maintenance status

    @Test func statusReflectsRecordedFacts() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext

        let blank = try makeWatch(context, name: "Blank")
        #expect(MaintenanceOverview.summary(for: blank, now: now).status == .unknown)           // nothing recorded is not "good"

        let serviced = try makeWatch(context, name: "Serviced")
        var draft = ServiceRecordDraft(currency: "EUR"); draft.date = day(-400); draft.serviceType = .fullService
        draft.waterResistanceTested = true
        try ServiceRecordEditor.save(draft, for: serviced, in: context, now: now)
        let good = MaintenanceOverview.summary(for: serviced, now: now)
        #expect(good.status == .good)
        #expect(good.lastService == day(-400) && good.waterResistanceCheck == day(-400))

        let soon = try makeWatch(context, name: "Soon")
        let upcomingTask = ServiceTask(kind: .fullService, title: "Full service", dueDate: day(30)); context.insert(upcomingTask); upcomingTask.watch = soon
        let upcoming = MaintenanceOverview.summary(for: soon, now: now)
        #expect(upcoming.status == .upcoming)
        #expect(upcoming.nextCheckTitle == "Full service" && upcoming.nextCheckDate == day(30))

        let late = try makeWatch(context, name: "Late")
        let overdueTask = ServiceTask(kind: .custom, title: "Strap", dueDate: day(-5)); context.insert(overdueTask); overdueTask.watch = late
        let attention = MaintenanceOverview.summary(for: late, now: now)
        #expect(attention.status == .attention)
        #expect(attention.reasons.contains { $0.contains("overdue") })

        let far = try makeWatch(context, name: "Far")
        let distant = ServiceTask(kind: .custom, title: "Later", dueDate: day(400)); context.insert(distant); distant.watch = far
        #expect(MaintenanceOverview.summary(for: far, now: now).status == .good)               // due beyond the 90-day horizon
        #expect(MaintenanceStatus.attention.rank < MaintenanceStatus.good.rank)
    }

    @Test func sampleCollectionMaintenanceSummary() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext)
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        func status(_ ref: String) throws -> MaintenanceStatus {
            MaintenanceOverview.summary(for: try #require(watches.first { $0.reference == ref })).status
        }
        #expect(try status("126334") == .upcoming)               // Datejust: water test due in about 2 months
        #expect(try status("310.30.42.50.01.001") == .upcoming)  // Speedmaster: full service due next month
        #expect(try status("542.NX.1171.RX") == .attention)      // Hublot: timing trend
        #expect(try status("126610LV") == .unknown)              // Submariner: no service history or reminders
    }

    @Test func routerServiceActionsNeedASelectedWatchInTheRightSection() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let router = AppRouter(section: .maintenance)
        router.modelContext = context

        #expect(!router.canPerform(.addServiceRecord) && !router.canPerform(.addReminder))
        router.selectedWatchIDs = [watch.id]
        #expect(router.canPerform(.addServiceRecord) && router.canPerform(.addReminder))
        router.perform(.addServiceRecord)
        #expect(router.activeSheet == .serviceRecord(watch.id))
        router.perform(.addReminder)
        #expect(router.activeSheet == .reminder(watch.id))

        router.section = .timing
        #expect(!router.canPerform(.addServiceRecord))
        #expect(AppAction.addMenuActions(for: .maintenance) == [.addServiceRecord, .addReminder])
    }

    @Test func reminderSheetExplainsWhyNoNotificationWillAppear() {
        #expect(ReminderSheet.explanation(for: .scheduled(.now)) == nil)
        #expect(ReminderSheet.explanation(for: .noDueDate) == nil)
        #expect(ReminderSheet.explanation(for: .notAuthorized)?.contains("System Settings") == true)
        #expect(ReminderSheet.explanation(for: .disabledInSettings)?.contains("turned off in Settings") == true)
        #expect(ReminderSheet.explanation(for: .alreadyPast)?.contains("overdue") == true)
    }
}
