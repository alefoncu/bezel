import SwiftData
import SwiftUI

enum WindowID {
    static let main = "main"
    static let watchDetail = "watch-detail"
    static let help = "help"
}

enum AppSheet: Identifiable, Hashable {
    case addWatch
    case editWatch(UUID)
    case recordValuation(UUID)
    case timing(UUID)
    case serviceRecord(UUID)
    case reminder(UUID)
    case addDream
    case wearLog(UUID)
    case compare

    var id: String {
        switch self {
        case .addWatch: "add-watch"
        case .editWatch(let id): "edit-\(id)"
        case .recordValuation(let id): "valuation-\(id)"
        case .timing(let id): "timing-\(id)"
        case .serviceRecord(let id): "service-\(id)"
        case .reminder(let id): "reminder-\(id)"
        case .addDream: "add-dream"
        case .wearLog(let id): "wear-\(id)"
        case .compare: "compare"
        }
    }
}

enum CollectionViewMode: String, CaseIterable, Identifiable {
    case gallery, list

    var id: String { rawValue }
    var title: String { loc(self == .gallery ? loc("Gallery") : loc("List")) }
    var systemImage: String { self == .gallery ? "square.grid.2x2" : "list.bullet" }
}

/// Which part of the collection My Watches shows.
enum CollectionFilter: String, CaseIterable, Identifiable {
    case owned, archived

    var id: String { rawValue }
    var title: String { loc(self == .owned ? loc("Owned") : "Archived & Sold") }
}

/// Per-window navigation state and the actions that change data from menus and context menus.
/// Each main window owns its own router, exposed to commands through a focused scene value.
/// The data actions of the File menu.
enum DataRequest: Equatable {
    case exportSummary, exportInsurance, exportPDF, importCSV, saveBackup, restoreBackup

    var needsWatches: Bool {
        switch self {
        case .exportSummary, .exportInsurance, .exportPDF, .saveBackup: true
        case .importCSV, .restoreBackup: false
        }
    }
}

@MainActor
@Observable
final class AppRouter {
    var section: AppSection {
        didSet {
            guard section != oldValue else { return }
            openWatchID = nil
            searchText = ""
            // A selection left behind would let menus act on a watch that is no longer on screen.
            selectedWatchIDs = []
        }
    }
    /// The watch whose page is showing in the content area, over the current section.
    var openWatchID: UUID?
    /// Set in a single-watch window: there is no collection there, only actions on this watch.
    private(set) var pinnedWatchID: UUID?
    var selectedWatchIDs: Set<UUID> = []
    var isInspectorPresented = false
    var columnVisibility: NavigationSplitViewVisibility = .automatic
    var searchText = ""
    var activeSheet: AppSheet?
    var collectionFilter: CollectionFilter = .owned
    var pendingDeletion: Set<UUID> = []
    /// A dream watch the user is about to move into the collection (needs confirming).
    var pendingAcquisition: UUID?
    var errorMessage: String?
    /// The watch shown in the Timing section.
    var timingWatchID: UUID?
    var selectedDocumentIDs: Set<UUID> = []
    /// Set by the Import Document action; the Documents screen presents the file picker.
    var isImportingDocuments = false
    var isImportingChrono24 = false
    /// Bumped to move the cursor to the search field.
    var searchFocusRequest = 0
    /// What the File menu asked for; `DataFlows` presents it.
    var dataRequest: DataRequest?

    /// Remembered across launches.
    var viewMode: CollectionViewMode {
        didSet { UserDefaults.standard.set(viewMode.rawValue, forKey: SettingsKey.collectionViewMode) }
    }

    /// Set by the root view so actions can reach the data store and file storage.
    var modelContext: ModelContext?
    var services: AppServices?
    /// Background clean-up (notifications) started by the last delete or archive; tests await it.
    var pendingCleanup: Task<Void, Never>?

    init(section: AppSection = .overview) {
        self.section = section
        let stored = UserDefaults.standard.string(forKey: SettingsKey.collectionViewMode)
        self.viewMode = stored.flatMap(CollectionViewMode.init(rawValue:)) ?? .gallery
    }

    /// The router of a single-watch window.
    convenience init(pinnedTo watchID: UUID) {
        self.init(section: .myWatches)
        pinnedWatchID = watchID
        open(watchID)
    }

    /// The selected watch when exactly one is selected.
    var selectedWatchID: UUID? {
        selectedWatchIDs.count == 1 ? selectedWatchIDs.first : nil
    }

    func toggleInspector() { isInspectorPresented.toggle() }

    /// Shows a watch's page without leaving the current section, so Back returns where you were.
    func open(_ id: UUID) {
        selectedWatchIDs = [id]
        openWatchID = id
    }

    /// The sidebar and View menu: always lands on the section's first page.
    func go(to section: AppSection) {
        searchText = ""
        openWatchID = nil
        self.section = section
    }

    // MARK: - Actions

    /// The watch timing actions apply to: the Timing section's watch, otherwise the selected one.
    var timingTargetWatchID: UUID? {
        section == .timing ? timingWatchID : selectedWatchID
    }

    func activeSession(for watchID: UUID?) -> TimingSession? {
        guard let watchID, let modelContext else { return nil }
        let descriptor = FetchDescriptor<Watch>(predicate: #Predicate { $0.id == watchID })
        return (try? modelContext.fetch(descriptor))?.first?.allTimingSessions.first { $0.status == .active }
    }

    /// Whether a watch still exists. Another window may have deleted it, so actions re-check. With no
    /// store attached (previews) there is nothing to check against, so it is assumed to exist.
    func watchExists(_ id: UUID?) -> Bool {
        guard let id else { return false }
        guard let modelContext else { return true }
        let descriptor = FetchDescriptor<Watch>(predicate: #Predicate { $0.id == id })
        return ((try? modelContext.fetchCount(descriptor)) ?? 0) > 0
    }

    func canPerform(_ action: AppAction) -> Bool {
        if pinnedWatchID != nil {
            // These need the collection window.
            switch action {
            case .addWatch, .addDreamWatch, .importDocument, .exportCollection, .compareWatches, .showGalleryView, .showListView:
                return false
            default: break
            }
        }
        return switch action {
        case .importDocument, .addDreamWatch, .exportCollection: true
        case .logWear, .logWearOnDate: watchExists(timingTargetWatchID) && section != .dreamCollection && !isWanted(timingTargetWatchID)
        case .startTimingSession: watchExists(timingTargetWatchID) && !isWanted(timingTargetWatchID)
        case .addServiceRecord, .addReminder: watchExists(selectedWatchID) && !isWanted(selectedWatchID) && (openWatchID != nil || [.myWatches, .overview, .maintenance].contains(section))
        case .addMeasurement, .endTimingSession: activeSession(for: timingTargetWatchID) != nil
        case .addWatch: true
        case .editWatch, .archiveWatch, .recordValuation: watchExists(selectedWatchID) && (openWatchID != nil || section == .myWatches || section == .overview)
        case .showGalleryView, .showListView: section == .myWatches
        case .compareWatches: true
        }
    }

    private func isWanted(_ id: UUID?) -> Bool {
        guard let id else { return false }
        return watches(with: [id]).first?.ownershipStatus == .dream
    }

    func perform(_ action: AppAction) {
        guard canPerform(action) else { return }
        switch action {
        case .addWatch: activeSheet = .addWatch
        case .editWatch: if let id = selectedWatchID { activeSheet = .editWatch(id) }
        case .startTimingSession, .addMeasurement: if let id = timingTargetWatchID { activeSheet = .timing(id) }
        case .endTimingSession:
            if let session = activeSession(for: timingTargetWatchID), let modelContext {
                run { try TimingService.endSession(session, in: modelContext) }
            }
        case .addDreamWatch: activeSheet = .addDream
        case .logWear: if let id = timingTargetWatchID { wearToday([id]) }
        case .logWearOnDate: if let id = timingTargetWatchID { activeSheet = .wearLog(id) }
        case .exportCollection:
            dataRequest = .saveBackup
        case .importDocument:
            section = .documents
            isImportingDocuments = true
        case .addServiceRecord: if let id = selectedWatchID { activeSheet = .serviceRecord(id) }
        case .addReminder: if let id = selectedWatchID { activeSheet = .reminder(id) }
        case .recordValuation: if let id = selectedWatchID { activeSheet = .recordValuation(id) }
        case .archiveWatch: setArchived(true, ids: selectedWatchIDs)
        case .showGalleryView: viewMode = .gallery
        case .showListView: viewMode = .list
        case .compareWatches: activeSheet = .compare
        }
    }

    /// Marks watches worn today. Already-worn watches are left as they are (this never removes a day).
    func wearToday(_ ids: Set<UUID>) {
        guard let modelContext else { return }
        run {
            for watch in self.watches(with: ids) where !WearService.isWorn(watch) {
                try WearService.wear(watch, in: modelContext)
                Haptics.tap()
            }
        }
    }

    func setArchived(_ archived: Bool, ids: Set<UUID>) {
        guard let modelContext else { return }
        run { try WatchEditor.setArchived(archived, for: self.watches(with: ids), in: modelContext) }
        selectedWatchIDs.subtract(ids)
        resyncReminders()
    }

    func markSold(_ ids: Set<UUID>) {
        guard let modelContext else { return }
        run { try WatchEditor.markSold(self.watches(with: ids), in: modelContext) }
        selectedWatchIDs.subtract(ids)
        resyncReminders()
    }

    func requestDelete(_ ids: Set<UUID>) {
        pendingDeletion = ids
    }

    /// Whether the menu bar can delete what is selected: only where that selection is on screen.
    var canDeleteSelection: Bool {
        !selectedWatchIDs.isEmpty && (openWatchID != nil || [.myWatches, .overview].contains(section))
    }

    func requestDeleteSelection() {
        guard canDeleteSelection else { return }
        requestDelete(selectedWatchIDs)
    }

    func confirmDeletion() {
        guard let modelContext else { return }
        let ids = pendingDeletion
        pendingDeletion = []
        let doomed = watches(with: ids)
        let identifiers = ReminderService.notificationIdentifiers(for: doomed)
        run {
            try WatchEditor.delete(doomed, in: modelContext,
                                   imageStorage: self.services?.imageStorage, documentStorage: self.services?.documents)
        }
        selectedWatchIDs.subtract(ids)
        if let openWatchID, ids.contains(openWatchID) { self.openWatchID = nil }
        // A deleted watch must not leave reminders behind that would still fire.
        if let scheduler = services?.notifications, !identifiers.isEmpty {
            pendingCleanup = Task { await scheduler.cancel(identifiers: identifiers) }
        }
    }

    func confirmAcquisition() {
        guard let id = pendingAcquisition, let modelContext else { return }
        pendingAcquisition = nil
        run {
            guard let watch = self.watches(with: [id]).first else { return }
            try DreamWatchEditor.markAsAcquired(watch, in: modelContext)
            self.collectionFilter = .owned
            self.section = .myWatches
            self.open(id)
            self.activeSheet = .editWatch(id)          // add the purchase details
        }
    }

    /// Goes to a watch in the collection (or the dream collection) and selects it.
    func reveal(_ watch: Watch) {
        searchText = ""
        collectionFilter = watch.ownershipStatus == .owned ? .owned : .archived
        section = watch.ownershipStatus == .dream ? .dreamCollection : .myWatches
        open(watch.id)
    }

    /// Brings pending reminder notifications in line after a change of ownership status.
    private func resyncReminders() {
        guard let modelContext, let scheduler = services?.notifications else { return }
        pendingCleanup = Task { await ReminderService.syncAll(in: modelContext, scheduler: scheduler) }
    }

    private func watches(with ids: Set<UUID>) -> [Watch] {
        guard let modelContext, !ids.isEmpty else { return [] }
        let list = Array(ids)
        let descriptor = FetchDescriptor<Watch>(predicate: #Predicate { list.contains($0.id) })
        return (try? modelContext.fetch(descriptor)) ?? []
    }

    private func run(_ work: () throws -> Void) {
        do { try work() } catch { errorMessage = error.localizedDescription }
    }
}

extension FocusedValues {
    @Entry var appRouter: AppRouter?
}
