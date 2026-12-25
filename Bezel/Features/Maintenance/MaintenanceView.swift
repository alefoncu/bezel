import SwiftData
import SwiftUI

/// Flat, sortable snapshot of a watch's maintenance state for the table.
struct MaintenanceRow: Identifiable, Hashable {
    let id: UUID
    let watch: Watch
    let summary: MaintenanceSummary
    let name: String
    let lastServiceSort: Date
    let nextCheckSort: Date
    let waterSort: Date
    let statusRank: Int
    let timingRank: Int

    @MainActor
    init(_ watch: Watch) {
        self.watch = watch
        id = watch.id
        summary = MaintenanceOverview.summary(for: watch)
        name = watch.displayName
        lastServiceSort = summary.lastService ?? .distantPast
        nextCheckSort = summary.nextCheckDate ?? .distantFuture
        waterSort = summary.waterResistanceCheck ?? .distantPast
        statusRank = summary.status.rank
        timingRank = [HealthStatus.attention, .good, .excellent, .unknown].firstIndex(of: summary.timingHealth) ?? 3
    }

    static func == (lhs: MaintenanceRow, rhs: MaintenanceRow) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// The complete list of what is pending, laid out as an agenda: when, which watch, why, and what to do
/// about it. Clicking a watch opens its page.
struct MaintenanceView: View {
    @Bindable var router: AppRouter
    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)])
    private var allWatches: [Watch]
    @State private var showsWithoutHistory = false
    @State private var showsUpToDate = false
    @State private var lastDone: (task: ServiceTask, next: ServiceTask?, message: String)?
    @State private var errorMessage: String?

    private var owned: [Watch] { allWatches.filter { $0.ownershipStatus == .owned } }

    var body: some View {
        let agenda = MaintenanceOverview.agenda(for: allWatches)
        Group {
            if owned.isEmpty {
                NoWatchesView(router: router)
            } else {
                list(agenda)
            }
        }
        .cabinetBackground()
        .safeAreaInset(edge: .bottom) { undoBar }
        .alert("Couldn't Save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func list(_ agenda: CareAgenda) -> some View {
        // The same figure as the sidebar badge and Today.
        let pending = agenda.now.count + agenda.upcoming.count
        let notes = notes(excluding: agenda.withoutHistory)
        return ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                ScreenHeader(title: loc("Care"), eyebrow: pending == 0 ? loc("Nothing due now")
                             : plural(pending, "%lld thing to do", "%lld things to do")) {
                    addMenu
                }
                chapter(loc("Now"), items: agenda.now)
                chapter(loc("Next 90 Days"), items: agenda.upcoming)
                if pending == 0 {
                    Label("Nothing due now", systemImage: "checkmark.circle")
                        .foregroundStyle(Theme.ink2)
                }
                notesChapter(notes)
                if !DocumentGaps.gaps(in: allWatches).isEmpty {
                    MissingPapersStrip()
                }
                folded(agenda.withoutHistory, isExpanded: $showsWithoutHistory,
                       title: plural(agenda.withoutHistory.count, "%lld watch without history", "%lld watches without history"),
                       offersLogging: true)
                folded(agenda.upToDate, isExpanded: $showsUpToDate,
                       title: plural(agenda.upToDate.count, "%lld watch up to date", "%lld watches up to date"),
                       offersLogging: false)
            }
            .padding(Theme.margin)
            .frame(maxWidth: 1100, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    private var addMenu: some View {
        Menu("Add") {
            Menu("Add Reminder…") {
                ForEach(owned, id: \.id) { watch in
                    Button(watch.displayName) { router.activeSheet = .reminder(watch.id) }
                }
            }
            Menu("Add Service Record…") {
                ForEach(owned, id: \.id) { watch in
                    Button(watch.displayName) { router.activeSheet = .serviceRecord(watch.id) }
                }
            }
        }
        .menuStyle(.button)
        .buttonStyle(.cabinet)
        .fixedSize()
        .help("Add a reminder or a service record")
    }

    // MARK: Pending

    @ViewBuilder
    private func chapter(_ title: String, items: [CareItem]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ChapterHeading(title: title) { Text(items.count.formatted()) }
                    .padding(.bottom, Spacing.xs)
                ForEach(items) { item in
                    itemRow(item)
                    Hairline()
                }
            }
        }
    }

    private func itemRow(_ item: CareItem) -> some View {
        let date: String
        let reason: String
        var reasonColor = item.isOverdue ? Theme.overdue : Theme.soon
        if let due = item.dueDate {
            date = Self.shortDate(due)
        } else {
            date = loc("Today")
        }
        switch item.kind {
        case .task(let task) where !item.isOverdue:
            // The date column already says when.
            reason = task.title
            reasonColor = Theme.ink
        default:
            reason = item.reason
        }
        return CareRow(watch: item.watch, date: date, dateColor: item.isOverdue ? Theme.overdue : Theme.ink2,
                       reason: reason, reasonColor: reasonColor) {
            router.open(item.watch.id)
        } actions: {
            switch item.kind {
            case .measurement, .timing:
                Button("Measure") { router.activeSheet = .timing(item.watch.id) }
                    .buttonStyle(.cabinet)
            case .task:
                Button("Log Service") { router.activeSheet = .serviceRecord(item.watch.id) }
                    .buttonStyle(.cabinet)
                    .help("Records the work and completes the reminder")
            }
        } menu: {
            if case .task(let task) = item.kind {
                Button("Mark Done", systemImage: "checkmark.circle") { markDone(task, watch: item.watch) }
                Hairline()
            }
            watchActions(item.watch)
        }
    }

    @ViewBuilder
    private func watchActions(_ watch: Watch) -> some View {
        Button("Add Service Record…", systemImage: "wrench.and.screwdriver") { router.activeSheet = .serviceRecord(watch.id) }
        Button("Add Reminder…", systemImage: "bell.badge") { router.activeSheet = .reminder(watch.id) }
        Button("See Watch", systemImage: "arrow.right") { router.open(watch.id) }
    }

    private static func shortDate(_ date: Date) -> String {
        Calendar.current.isDate(date, equalTo: .now, toGranularity: .year) || date > .now
            ? date.formatted(.dateTime.day().month(.abbreviated))
            : date.formatted(.dateTime.month(.abbreviated).year(.twoDigits))
    }

    // MARK: Value and wanted

    /// The rest of what Today mentions, so nothing is only announced and never listed.
    private func notes(excluding withoutHistory: [Watch]) -> [(item: AttentionItem, watch: Watch)] {
        let listed = Set(withoutHistory.map(\.id))
        let byID = Dictionary(allWatches.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return AttentionService.items(for: allWatches).compactMap { item in
            switch item.kind {
            case .staleValuation, .missingValuation, .dreamTarget: break
            case .noServiceHistory: if listed.contains(item.watchID) { return nil }
            case .timingInProgress, .serviceOverdue, .serviceDue, .timingChange: return nil
            }
            return byID[item.watchID].map { (item, $0) }
        }
    }

    @ViewBuilder
    private func notesChapter(_ notes: [(item: AttentionItem, watch: Watch)]) -> some View {
        if !notes.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ChapterHeading(title: loc("Value and Wanted")) { Text(notes.count.formatted()) }
                    .padding(.bottom, Spacing.xs)
                ForEach(notes, id: \.item.id) { note in
                    CareRow(watch: note.watch, date: "", reason: note.item.reason) {
                        router.open(note.watch.id)
                    } actions: {
                        switch note.item.kind {
                        case .staleValuation, .missingValuation:
                            Button("Add Value") { router.activeSheet = .recordValuation(note.watch.id) }
                                .buttonStyle(.cabinet)
                        case .noServiceHistory:
                            Button("Log Service") { router.activeSheet = .serviceRecord(note.watch.id) }
                                .buttonStyle(.cabinet)
                        default:
                            Button("See Watch") { router.open(note.watch.id) }
                                .buttonStyle(.cabinet)
                        }
                    } menu: {
                        if note.watch.ownershipStatus == .owned {
                            watchActions(note.watch)
                        } else {
                            Button("See Watch", systemImage: "arrow.right") { router.open(note.watch.id) }
                        }
                    }
                    Hairline()
                }
            }
        }
    }

    // MARK: Nothing pending

    @ViewBuilder
    private func folded(_ watches: [Watch], isExpanded: Binding<Bool>, title: String, offersLogging: Bool) -> some View {
        if !watches.isEmpty {
            DisclosureGroup(isExpanded: isExpanded) {
                VStack(spacing: 0) {
                    ForEach(watches, id: \.id) { watch in
                        CareRow(watch: watch, date: "", reason: watch.reference) {
                            router.open(watch.id)
                        } actions: {
                            if offersLogging {
                                Button("Log Service") { router.activeSheet = .serviceRecord(watch.id) }
                                    .buttonStyle(.cabinet)
                            }
                        } menu: {
                            watchActions(watch)
                        }
                        Hairline()
                    }
                }
                .padding(.top, Spacing.s)
            } label: {
                Text(title).font(.system(size: 13, weight: .semibold))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cabinetCard()
        }
    }

    // MARK: Undo

    @ViewBuilder
    private var undoBar: some View {
        if let done = lastDone {
            VStack(spacing: 0) {
                Hairline()
                HStack(spacing: Spacing.m) {
                    Label(done.message, systemImage: "checkmark.circle.fill").lineLimit(2)
                    Spacer(minLength: Spacing.m)
                    Button("Undo") { undo() }.buttonStyle(.cabinet)
                    Button("Close", systemImage: "xmark") { lastDone = nil }
                        .labelStyle(.iconOnly).buttonStyle(.borderless)
                }
                .padding(.horizontal, Theme.margin)
                .padding(.vertical, Spacing.m)
            }
            .background(Theme.surface)
        }
    }

    private func markDone(_ task: ServiceTask, watch: Watch) {
        let message = locf("%@ · %@ done.", watch.displayName, task.title)
        Task {
            do {
                let next = try await ReminderService.complete(task, in: context, scheduler: services.notifications)
                lastDone = (task, next, message)
                Haptics.tap()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func undo() {
        guard let done = lastDone else { return }
        lastDone = nil
        Task {
            do {
                try await ReminderService.reopen(done.task, removing: done.next, in: context, scheduler: services.notifications)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

/// One line of the agenda: date in a fixed column, watch, reason, and the actions at the right.
private struct CareRow<Actions: View, MenuItems: View>: View {
    let watch: Watch
    let date: String
    var dateColor: Color = Theme.ink2
    let reason: String
    var reasonColor: Color = Theme.ink2
    let open: () -> Void
    @ViewBuilder var actions: Actions
    @ViewBuilder var menu: MenuItems

    var body: some View {
        HStack(spacing: Spacing.m) {
            Button(action: open) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.m) {
                        lead
                        name.frame(width: 230, alignment: .leading)
                        reasonText.frame(minWidth: 180, idealWidth: 180, maxWidth: .infinity, alignment: .leading)
                    }
                    HStack(spacing: Spacing.m) {
                        lead
                        VStack(alignment: .leading, spacing: 3) {
                            name
                            reasonText
                        }
                        .frame(minWidth: 150, idealWidth: 150, maxWidth: .infinity, alignment: .leading)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            actions.fixedSize()
            Menu {
                menu
            } label: {
                Image(systemName: "ellipsis").frame(width: 20, height: 20).contentShape(.rect)
            }
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("More Actions")
        }
        .padding(.vertical, Spacing.s)
        .contextMenu { menu }
    }

    private var lead: some View {
        HStack(spacing: Spacing.m) {
            Text(date)
                .font(.system(size: 13).monospacedDigit())
                .foregroundStyle(dateColor)
                .lineLimit(1)
                .frame(width: 56, alignment: .leading)
            WatchThumbnail(watch: watch, size: 40)
        }
    }

    private var name: some View {
        Text(watch.displayName).font(.display(15)).lineLimit(2)
    }

    private var reasonText: some View {
        Text(reason).font(.system(size: 13)).foregroundStyle(reasonColor).lineLimit(2).help(reason)
    }
}
