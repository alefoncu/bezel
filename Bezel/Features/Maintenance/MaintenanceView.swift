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

/// What needs care, most urgent first, each with its button. Clicking a watch opens its page.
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

    var body: some View {
        let agenda = MaintenanceOverview.agenda(for: allWatches)
        Group {
            if !allWatches.contains(where: { $0.ownershipStatus == .owned }) {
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
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                ScreenHeader(title: loc("Care"), eyebrow: agenda.now.isEmpty ? loc("Nothing due now")
                             : plural(agenda.now.count, "%lld thing to do now", "%lld things to do now"))
                group(loc("Now"), color: Theme.soon, items: agenda.now)
                group(loc("Next 90 Days"), color: .secondary, items: agenda.upcoming)
                if agenda.now.isEmpty && agenda.upcoming.isEmpty {
                    Label("Nothing due now", systemImage: "checkmark.circle")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cabinetCard()
                }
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
            .padding(Spacing.xl)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func group(_ title: String, color: Color, items: [CareItem]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Eyebrow(title, color: color).accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        itemRow(item)
                        if item.id != items.last?.id { Divider() }
                    }
                }
                .cabinetCard(padding: Spacing.l)
                .padding(.vertical, 0)
            }
        }
    }

    private func itemRow(_ item: CareItem) -> some View {
        WatchTaskRow(watch: item.watch, reason: item.reason, reasonColor: item.isOverdue ? Theme.overdue : .secondary) {
            router.open(item.watch.id)
        } actions: {
            HStack(spacing: Spacing.s) {
                switch item.kind {
                case .measurement, .timing:
                    Button("Measure") { router.activeSheet = .timing(item.watch.id) }
                        .buttonStyle(.cabinetPrimary)
                case .task(let task):
                    Button("Mark as Done") { markDone(task, watch: item.watch) }
                        .buttonStyle(.cabinet)
                        .help("Marks the reminder as done today")
                    Button("Log Service") { router.activeSheet = .serviceRecord(item.watch.id) }
                        .buttonStyle(.cabinet)
                        .help("Records the work and completes the reminder")
                }
            }
            .controlSize(.large)
        }
        .contextMenu {
            Button("Add Service Record…", systemImage: "wrench.and.screwdriver") { router.activeSheet = .serviceRecord(item.watch.id) }
            Button("Add Reminder…", systemImage: "bell.badge") { router.activeSheet = .reminder(item.watch.id) }
        }
    }

    @ViewBuilder
    private func folded(_ watches: [Watch], isExpanded: Binding<Bool>, title: String, offersLogging: Bool) -> some View {
        if !watches.isEmpty {
            DisclosureGroup(isExpanded: isExpanded) {
                VStack(spacing: 0) {
                    ForEach(watches, id: \.id) { watch in
                        WatchTaskRow(watch: watch, reason: watch.reference) {
                            router.open(watch.id)
                        } actions: {
                            if offersLogging {
                                Button("Log Service") { router.activeSheet = .serviceRecord(watch.id) }
                                    .buttonStyle(.cabinet)
                            }
                        }
                    }
                }
                .padding(.top, Spacing.s)
            } label: {
                Text(title).font(.system(size: 13.5, weight: .semibold))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cabinetCard(padding: Spacing.l)
        }
    }

    @ViewBuilder
    private var undoBar: some View {
        if let done = lastDone {
            HStack(spacing: Spacing.m) {
                Label(done.message, systemImage: "checkmark.circle.fill").lineLimit(2)
                Spacer(minLength: Spacing.m)
                Button("Undo") { undo() }
                Button("Close", systemImage: "xmark") { lastDone = nil }
                    .labelStyle(.iconOnly).buttonStyle(.borderless)
            }
            .padding(Spacing.m)
            .background(.bar)
        }
    }

    private func markDone(_ task: ServiceTask, watch: Watch) {
        let message = locf("%@ · %@ marked as done.", watch.displayName, task.title)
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
