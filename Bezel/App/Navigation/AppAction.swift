import SwiftUI

/// Commands offered in menus, the toolbar and Quick Actions.
enum AppAction: String, CaseIterable, Identifiable {
    case addWatch, addDreamWatch, editWatch, recordValuation, logWear, logWearOnDate, archiveWatch
    case startTimingSession, addMeasurement, endTimingSession
    case addServiceRecord, addReminder, importDocument
    case exportCollection
    case showGalleryView, showListView
    case surpriseMe, compareWatches

    var id: String { rawValue }

    var title: String {
        switch self {
        case .addWatch: loc("Add Watch")
        case .addDreamWatch: loc("Add Dream Watch…")
        case .editWatch: loc("Edit Watch")
        case .recordValuation: loc("Record Valuation…")
        case .logWear: loc("Log Wear Today")
        case .logWearOnDate: loc("Log Wear on Another Day…")
        case .archiveWatch: loc("Archive Watch")
        case .startTimingSession: loc("Start Timing Session")
        case .addMeasurement: loc("Add Measurement")
        case .endTimingSession: loc("End Session")
        case .addServiceRecord: loc("Add Service Record…")
        case .addReminder: loc("Add Reminder…")
        case .importDocument: loc("Import Document…")
        case .exportCollection: loc("Export Collection…")
        case .showGalleryView: loc("Gallery View")
        case .showListView: loc("List View")
        case .surpriseMe: loc("Surprise Me…")
        case .compareWatches: loc("Compare Watches…")
        }
    }

    var systemImage: String {
        switch self {
        case .addWatch: "plus"
        case .addDreamWatch: "sparkles"
        case .editWatch: "pencil"
        case .recordValuation: "chart.line.uptrend.xyaxis"
        case .logWear: "checkmark.circle"
        case .logWearOnDate: "calendar.badge.plus"
        case .archiveWatch: "archivebox"
        case .startTimingSession: "gauge.with.needle"
        case .addMeasurement: "scope"
        case .endTimingSession: "stop.circle"
        case .addServiceRecord: "wrench.and.screwdriver"
        case .addReminder: "bell.badge"
        case .importDocument: "doc.badge.plus"
        case .exportCollection: "square.and.arrow.up"
        case .showGalleryView: "square.grid.2x2"
        case .showListView: "list.bullet"
        case .surpriseMe: "dice"
        case .compareWatches: "rectangle.split.3x1"
        }
    }

    /// Actions for the toolbar's Add menu, relevant to what the user is looking at.
    static func addMenuActions(for section: AppSection) -> [AppAction] {
        switch section {
        case .overview, .myWatches: [.addWatch, .addDreamWatch, .startTimingSession]
        case .dreamCollection: [.addDreamWatch]
        case .timing: [.startTimingSession, .addMeasurement]
        case .maintenance: [.addServiceRecord, .addReminder]
        case .documents: [.importDocument]
        case .insights, .reports: []
        }
    }
}

/// A menu item for an action. Enabled only when it applies to the current context (see `AppRouter.canPerform`).
struct ActionButton: View {
    let action: AppAction
    let router: AppRouter?
    var shortcut: KeyboardShortcut?

    init(_ action: AppAction, router: AppRouter?, shortcut: KeyboardShortcut? = nil) {
        self.action = action
        self.router = router
        self.shortcut = shortcut
    }

    var body: some View {
        Button(action.title, systemImage: action.systemImage) {
            router?.perform(action)
        }
        .keyboardShortcut(shortcut)
        .disabled(router?.canPerform(action) != true)
    }
}
