import SwiftUI

/// Menu bar commands. Standard Edit, Window and Help menus come from the system.
struct AppCommands: Commands {
    @FocusedValue(\.appRouter) private var router: AppRouter?
    @Environment(\.openWindow) private var openWindow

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
                Button("Collection Summary (CSV)…") { router?.dataRequest = .exportSummary }
                Button("Insurance Inventory (CSV)…") { router?.dataRequest = .exportInsurance }
                Button("Insurance Report (PDF)…") { router?.dataRequest = .exportPDF }
            }
            .disabled(router == nil)
            Menu("Import") {
                Button("From a Spreadsheet (CSV)…") { router?.dataRequest = .importCSV }
                Button("From Chrono24…") { router?.isImportingChrono24 = true }
            }
            .disabled(router == nil)
            ActionButton(.exportCollection, router: router)
            Button("Restore a Backup…", systemImage: "arrow.counterclockwise") { router?.dataRequest = .restoreBackup }
                .disabled(router == nil)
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
            Button("Search Collection", systemImage: "magnifyingglass") { router?.searchFocusRequest += 1 }
                .keyboardShortcut("f")
                .disabled(router == nil)
        }
        CommandGroup(before: .sidebar) {
            ActionButton(.showGalleryView, router: router, shortcut: KeyboardShortcut("1"))
            ActionButton(.showListView, router: router, shortcut: KeyboardShortcut("2"))
            Divider()
            ForEach(AppSection.secondary) { section in
                Button(section.title, systemImage: section.systemImage) {
                    router?.searchText = ""
                    router?.openWatchID = nil
                    router?.section = section
                }
                .disabled(router == nil)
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
