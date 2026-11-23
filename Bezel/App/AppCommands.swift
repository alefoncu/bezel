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
            Button("Import from Chrono24…", systemImage: "square.and.arrow.down") { router?.isImportingChrono24 = true }
                .disabled(router == nil)
            ActionButton(.exportCollection, router: router)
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
            Button("Quick Actions…", systemImage: "command") { router?.isQuickActionsPresented = true }
                .keyboardShortcut("k")
                .disabled(router == nil)
        }
        CommandGroup(before: .sidebar) {
            ActionButton(.showGalleryView, router: router, shortcut: KeyboardShortcut("1"))
            ActionButton(.showListView, router: router, shortcut: KeyboardShortcut("2"))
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
            Divider()
            ActionButton(.surpriseMe, router: router)
            ActionButton(.compareWatches, router: router)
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
