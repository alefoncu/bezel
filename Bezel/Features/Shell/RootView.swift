import CoreSpotlight
import SwiftData
import SwiftUI

/// The main window: sidebar, content and an optional inspector.
struct RootView: View {
    @State private var router: AppRouter
    @Environment(\.modelContext) private var modelContext
    @Environment(\.services) private var services
    @FocusState private var isSearching: Bool

    init() {
        let stored = UserDefaults.standard.string(forKey: SettingsKey.startupSection)
        let section = stored.flatMap(AppSection.init(rawValue:)) ?? .overview
        _router = State(initialValue: AppRouter(section: AppSection.primary.contains(section) ? section : .overview))
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $router.columnVisibility) {
            SidebarView(router: router)
        } detail: {
            SectionContentView(router: router)
                .navigationTitle(router.section.title)
                .searchable(text: $router.searchText, placement: .toolbar, prompt: loc("Search collection"))
                .searchFocused($isSearching)
                .onChange(of: router.searchFocusRequest) { isSearching = true }
                // ⌘K was the old command palette; it now does the same as ⌘F.
                .background { Button("") { router.searchFocusRequest += 1 }.keyboardShortcut("k").hidden() }
                // Only documents keep an inspector; a watch has its own page.
                .inspector(isPresented: Binding(
                    get: { router.section == .documents && router.isInspectorPresented },
                    set: { if router.section == .documents { router.isInspectorPresented = $0 } }
                )) {
                    DocumentInspectorHost(documentID: router.selectedDocumentIDs.count == 1 ? router.selectedDocumentIDs.first : nil)
                        .inspectorColumnWidth(min: 260, ideal: 300, max: 400)
                }
                .toolbar { MainToolbar(router: router) }
                // Each screen carries its own heading; the window keeps its title for menus and VoiceOver.
                .toolbar(removing: .title)
        }
        .frame(minWidth: 820, minHeight: 520)
        .focusedSceneValue(\.appRouter, router)
        .onAppear {
            router.modelContext = modelContext
            router.services = services
        }
        #if DEBUG
        .task {
            guard UISnapshot.isActive else { return }
            try? await Task.sleep(for: .milliseconds(600))
            UISnapshot.apply(to: router, context: modelContext)
        }
        #endif
        .task { await ReminderService.syncAll(in: modelContext, scheduler: services.notifications) }
        .background(DataFlows(router: router))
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
            case .addWatch: AddWatchSheet { router.reveal($0) }
            case .editWatch(let id): EditWatchSheet(watchID: id)
            case .recordValuation(let id): RecordValuationHost(watchID: id)
            case .timing(let id): TimingSyncHost(watchID: id)
            case .serviceRecord(let id): ServiceRecordHost(watchID: id)
            case .reminder(let id): ReminderHost(watchID: id)
            case .addDream: DreamWatchSheet()
            case .wearLog(let id): WearLogHost(watchID: id)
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
                        let previous = watch.currentEstimatedValue
                        _ = try? await MarketValueService.refresh(watch, using: services.marketData, in: context)
                        guard !watch.isDeleted else { continue }
                        await PriceAlertService.evaluate(watch, previous: previous, scheduler: services.notifications)
                    }
                    do { try await Task.sleep(for: .seconds(15 * 60)) } catch { return }
                }
            }
    }
}

private extension RootView {
    var deletionTitle: String {
        router.pendingDeletion.count == 1 ? loc("Delete this watch?") : plural(router.pendingDeletion.count, "Delete %lld watch?", "Delete %lld watches?")
    }
}

/// Routes the selected sidebar section to its screen.
struct SectionContentView: View {
    @Bindable var router: AppRouter

    var body: some View {
        Group {
            if !router.searchText.trimmed.isEmpty {
                SearchResultsView(router: router)
            } else if let id = router.openWatchID {
                OpenWatchView(watchID: id, router: router)
                    .id(id)
            } else {
                sectionContent
            }
        }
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
        }
    }
}

/// A watch's page inside the main window, with the way back.
private struct OpenWatchView: View {
    let router: AppRouter
    @Query private var matches: [Watch]

    init(watchID: UUID, router: AppRouter) {
        self.router = router
        _matches = Query(filter: #Predicate<Watch> { $0.id == watchID })
    }

    var body: some View {
        Group {
            if let watch = matches.first {
                WatchDetailView(watch: watch, onAcquire: { router.pendingAcquisition = watch.id })
                    .navigationTitle(watch.windowTitle)
            } else {
                ContentUnavailableView("Watch Not Found", systemImage: "clock.badge.questionmark")
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button("Back", systemImage: "chevron.left") { router.openWatchID = nil }
                    .keyboardShortcut("[")
                    .help("Back (⌘[)")
            }
        }
    }
}

/// Search and one way to add: everything else sits next to what it acts on.
struct MainToolbar: ToolbarContent {
    let router: AppRouter

    var body: some ToolbarContent {
        ToolbarSpacer(.flexible)
        ToolbarItem(placement: .primaryAction) {
            let action: AppAction = switch router.section {
            case .dreamCollection: .addDreamWatch
            case .documents: .importDocument
            default: .addWatch
            }
            ActionButton(action, router: router)
                .help(action.title)
        }
    }
}
