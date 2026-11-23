import CoreSpotlight
import SwiftData
import SwiftUI

/// The main window: sidebar, content and an optional inspector.
struct RootView: View {
    @State private var router: AppRouter
    @Environment(\.modelContext) private var modelContext
    @Environment(\.services) private var services

    init() {
        let stored = UserDefaults.standard.string(forKey: SettingsKey.startupSection)
        _router = State(initialValue: AppRouter(section: stored.flatMap(AppSection.init(rawValue:)) ?? .overview))
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $router.columnVisibility) {
            SidebarView(router: router)
        } detail: {
            SectionContentView(router: router)
                .navigationTitle(router.section.title)
                .searchable(text: $router.searchText, placement: .toolbar, prompt: loc("Search collection"))
                .inspector(isPresented: $router.isInspectorPresented) {
                    Group {
                        if router.section == .documents {
                            DocumentInspectorHost(documentID: router.selectedDocumentIDs.count == 1 ? router.selectedDocumentIDs.first : nil)
                        } else {
                            WatchInspectorHost(watchID: router.selectedWatchID, router: router, section: router.section)
                        }
                    }
                        .inspectorColumnWidth(min: 260, ideal: 300, max: 400)
                }
                .toolbar { MainToolbar(router: router) }
        }
        .frame(minWidth: 820, minHeight: 520)
        .focusedSceneValue(\.appRouter, router)
        .nativeTouchBar(MainTouchBarLayout.make(router: router))
        .onAppear {
            router.modelContext = modelContext
            router.services = services
        }
        .task { await ReminderService.syncAll(in: modelContext, scheduler: services.notifications) }
        .background(IndexingCoordinator())
        .background(MarketRefreshCoordinator())
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            guard let id = SpotlightIndexer.watchID(from: activity),
                  let watch = try? modelContext.fetch(FetchDescriptor<Watch>(predicate: #Predicate { $0.id == id })).first else { return }
            router.reveal(watch)
        }
        .sheet(isPresented: $router.isImportingChrono24) {
            Chrono24ImportView { router.reveal($0) }
        }
        .sheet(item: $router.activeSheet) { sheet in
            switch sheet {
            case .addWatch: AddWatchSheet()
            case .editWatch(let id): EditWatchSheet(watchID: id)
            case .recordValuation(let id): RecordValuationHost(watchID: id)
            case .timing(let id): TimingSyncHost(watchID: id)
            case .serviceRecord(let id): ServiceRecordHost(watchID: id)
            case .reminder(let id): ReminderHost(watchID: id)
            case .addDream: DreamWatchSheet()
            case .wearLog(let id): WearLogHost(watchID: id)
            case .surprise: SurpriseWatchSheet()
            case .compare: CompareWatchesSheet(preselected: router.selectedWatchIDs)
            }
        }
        .confirmationDialog(
            deletionTitle,
            isPresented: Binding(get: { !router.pendingDeletion.isEmpty }, set: { if !$0 { router.pendingDeletion = [] } }),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { router.confirmDeletion() }
        } message: {
            Text("This permanently deletes the watch with its valuations, timing, service history and documents. This can't be undone.")
        }
        .confirmationDialog(
            loc("Move this watch to My Watches?"),
            isPresented: Binding(get: { router.pendingAcquisition != nil }, set: { if !$0 { router.pendingAcquisition = nil } }),
            titleVisibility: .visible
        ) {
            Button("Move to My Watches") { router.confirmAcquisition() }
        } message: {
            Text("It joins your collection with its price history. Its target and alerts are removed, and you can add the purchase details next.")
        }
        .alert(
            loc("Something Went Wrong"),
            isPresented: Binding(get: { router.errorMessage != nil }, set: { if !$0 { router.errorMessage = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(router.errorMessage ?? "")
        }
    }
}

/// Keeps Spotlight and the widgets in sync with the collection. It lives in its own view so its
/// change signatures (which walk every watch) are recomputed only when the data changes, not each
/// time the main window re-renders (for example on every keystroke in the search field).
private struct IndexingCoordinator: View {
    @Query private var allWatches: [Watch]
    @AppStorage(SettingsKey.spotlightEnabled) private var spotlightEnabled = true
    @AppStorage(SettingsKey.hideValues) private var hideValues = false

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .task(id: spotlightSignature) { if !AppRuntime.isRunningTests { await SpotlightIndexer.reindex(allWatches) } }
            .task(id: widgetSignature) { if !AppRuntime.isRunningTests { WidgetSnapshotWriter.update(allWatches) } }
    }

    /// Changes whenever something the widgets show may have changed.
    var widgetSignature: Int {
        var hasher = Hasher()
        hasher.combine(hideValues)
        for watch in allWatches {
            hasher.combine(watch.id); hasher.combine(watch.currentEstimatedValue); hasher.combine(watch.ownershipStatus)
            hasher.combine(watch.allWearLogs.count)
            for task in watch.allServiceTasks { hasher.combine(task.dueDate); hasher.combine(task.isCompleted) }
        }
        return hasher.finalize()
    }

    /// Changes whenever something Spotlight shows about a watch changes.
    var spotlightSignature: Int {
        var hasher = Hasher()
        hasher.combine(spotlightEnabled)
        for watch in allWatches { hasher.combine(watch.id); hasher.combine(watch.displayName); hasher.combine(watch.reference); hasher.combine(watch.ownershipStatus) }
        return hasher.finalize()
    }
}

/// Polls tracked watches on launch, when their references change, and while Bezel is open.
private struct MarketRefreshCoordinator: View {
    @Query private var watches: [Watch]
    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services
    @AppStorage(SettingsKey.automaticMarketRefresh) private var enabled = true

    private struct Target: Hashable {
        let id: UUID
        let identity: WatchIdentity
        let currency: String
    }

    private var targets: [Target] {
        watches.filter { ($0.ownershipStatus == .owned || $0.ownershipStatus == .dream) && !$0.reference.trimmed.isEmpty }
            .map { Target(id: $0.id, identity: $0.marketIdentity, currency: $0.valuationCurrency) }
    }

    var body: some View {
        let targets = self.targets
        Color.clear.frame(width: 0, height: 0)
            .task(id: enabled ? Set(targets) : []) {
                guard enabled, !targets.isEmpty, !AppRuntime.isRunningTests else { return }
                while !Task.isCancelled {
                    let byID = Dictionary(watches.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                    for target in targets {
                        guard !Task.isCancelled else { return }
                        guard let watch = byID[target.id], !watch.isDeleted, watch.marketIdentity == target.identity else { continue }
                        _ = try? await MarketValueService.refresh(watch, using: services.marketData, in: context)
                    }
                    do { try await Task.sleep(for: .seconds(15 * 60)) } catch { return }
                }
            }
    }
}

private extension RootView {
    var deletionTitle: String {
        router.pendingDeletion.count == 1 ? loc("Delete this watch?") : "Delete \(router.pendingDeletion.count) watches?"
    }
}

/// Routes the selected sidebar section to its screen.
struct SectionContentView: View {
    @Bindable var router: AppRouter

    var body: some View {
        Group {
            if !router.searchText.trimmed.isEmpty {
                SearchResultsView(router: router)
            } else {
                sectionContent
            }
        }
        .sheet(isPresented: $router.isQuickActionsPresented) { QuickActionsSheet(router: router) }
    }

    @ViewBuilder
    private var sectionContent: some View {
        switch router.section {
        case .overview:
            OverviewView(router: router)
        case .myWatches:
            MyWatchesView(router: router)
        case .timing:
            TimingView(router: router)
        case .maintenance:
            MaintenanceView(router: router)
        case .documents:
            DocumentsView(router: router)
        case .dreamCollection:
            DreamCollectionView(router: router)
        case .insights:
            InsightsView(router: router)
        case .reports:
            ReportsView(router: router)
        }
    }
}

struct MainToolbar: ToolbarContent {
    let router: AppRouter

    var body: some ToolbarContent {
        let actions = AppAction.addMenuActions(for: router.section)
        ToolbarItem(placement: .primaryAction) {
            if !actions.isEmpty {
                Menu("Add", systemImage: "plus") {
                    ForEach(actions) { ActionButton($0, router: router) }
                }
                .help("Add")
            }
        }
        if router.section == .overview || router.section == .myWatches {
            ToolbarItem(placement: .primaryAction) { WearTodayMenu() }
            ToolbarItem(placement: .primaryAction) {
                Menu("Tools", systemImage: "wand.and.sparkles") {
                    ActionButton(.surpriseMe, router: router)
                    ActionButton(.compareWatches, router: router)
                }
                .help("Surprise Me and Compare Watches")
            }
        }
        ToolbarItem(placement: .primaryAction) {
            Button("Inspector", systemImage: "sidebar.trailing") {
                router.toggleInspector()
            }
            .help("Show or hide the inspector (⌥⌘I)")
        }
    }
}
