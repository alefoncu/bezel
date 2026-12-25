import SwiftUI

/// Menu bar commands. Standard Edit, Window and Help menus come from the system.
struct AppCommands: Commands {
    @FocusedValue(\.appRouter) private var router: AppRouter?
    @Environment(\.openWindow) private var openWindow

    /// Every screen, in sidebar order: ⌘1 to ⌘6, then Timing.
    private static let places: [AppSection] = [.overview, .myWatches, .maintenance, .dreamCollection, .insights, .documents, .timing]

    /// The router of a collection window; a single-watch window has no sections, search or files.
    private var library: AppRouter? { router?.pinnedWatchID == nil ? router : nil }

    var body: some Commands {
        SidebarCommands()
        InspectorCommands()
        ToolbarCommands()

        // File
        CommandGroup(replacing: .newItem) {
            ActionButton(.addWatch, router: router, shortcut: KeyboardShortcut("n"))
        }
        CommandGroup(after: .newItem) {
            Divider()
            ActionButton(.importDocument, router: router, shortcut: KeyboardShortcut("i", modifiers: [.command, .shift]))
            Divider()
            Menu("Export") {
                Button("Collection Summary (CSV)…") { library?.dataRequest = .exportSummary }
                Button("Insurance Inventory (CSV)…") { library?.dataRequest = .exportInsurance }
                Button("Insurance Report (PDF)…") { library?.dataRequest = .exportPDF }
            }
            .disabled(library == nil)
            Menu("Import") {
                Button("From a Spreadsheet (CSV)…") { library?.dataRequest = .importCSV }
                Button("From Chrono24…") { library?.isImportingChrono24 = true }
            }
            .disabled(library == nil)
            ActionButton(.exportCollection, router: router)
            Button("Restore a Backup…", systemImage: "arrow.counterclockwise") { library?.dataRequest = .restoreBackup }
                .disabled(library == nil)
        }

        // View
        CommandGroup(after: .toolbar) {
            // A plain button that reads the setting when pressed. Binding an @AppStorage value inside
            // Commands makes SwiftUI rebuild the menu endlessly.
            Button("Hide or Show Values", systemImage: "eye.slash") {
                let defaults = UserDefaults.standard
                defaults.set(!defaults.bool(forKey: SettingsKey.hideValues), forKey: SettingsKey.hideValues)
            }
            .keyboardShortcut("h", modifiers: [.command, .shift])
            Button("Search Collection", systemImage: "magnifyingglass") { library?.searchFocusRequest += 1 }
                .keyboardShortcut("f")
                .disabled(library == nil)
        }
        CommandGroup(before: .sidebar) {
            ActionButton(.showGalleryView, router: router, shortcut: KeyboardShortcut("1", modifiers: [.command, .option]))
            ActionButton(.showListView, router: router, shortcut: KeyboardShortcut("2", modifiers: [.command, .option]))
            Divider()
            ForEach(Array(Self.places.enumerated()), id: \.element) { index, section in
                Button(section.title, systemImage: section.systemImage) { library?.go(to: section) }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")))
                    .disabled(library == nil)
            }
            Divider()
        }

        CommandMenu("Watch") {
            Button("Open in New Window", systemImage: "macwindow.badge.plus") {
                if let id = router?.selectedWatchID {
                    openWindow(id: WindowID.watchDetail, value: id)
                }
            }
            .keyboardShortcut("o", modifiers: [.command, .shift])
            .disabled(router?.selectedWatchID == nil)

            Divider()
            ActionButton(.addWatch, router: router)
            ActionButton(.addDreamWatch, router: router)
            ActionButton(.editWatch, router: router)
                .keyboardShortcut("e")
            ActionButton(.compareWatches, router: router)
            ActionButton(.recordValuation, router: router)
            Divider()
            ActionButton(.logWear, router: router)
            ActionButton(.logWearOnDate, router: router)
            ActionButton(.addServiceRecord, router: router)
            ActionButton(.addReminder, router: router)
            Divider()
            ActionButton(.archiveWatch, router: router)
            Button("Delete…", systemImage: "trash") { router?.requestDeleteSelection() }
                .disabled(router?.canDeleteSelection != true)
        }

        CommandMenu("Timing") {
            ActionButton(.startTimingSession, router: router)
            ActionButton(.addMeasurement, router: router)
            ActionButton(.endTimingSession, router: router)
        }

        CommandGroup(replacing: .help) {
            Button("Bezel Help") { openWindow(id: WindowID.help) }
                .keyboardShortcut("?", modifiers: .command)
        }
    }
}
