import AppKit
import SwiftData
import SwiftUI

/// The menu bar item: see what's on the wrist and log a wear without opening the main window.
struct MenuBarContent: View {
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)]) private var watches: [Watch]
    @Environment(\.modelContext) private var context
    @Environment(\.openWindow) private var openWindow
    @State private var errorMessage: String?

    private var owned: [Watch] { watches.filter { $0.ownershipStatus == .owned } }

    var body: some View {
        if owned.isEmpty {
            Text("No watches yet")
        } else {
            Text("Wearing today")
            ForEach(owned, id: \.id) { watch in
                Toggle(watch.displayName, isOn: Binding(
                    get: { WearService.isWorn(watch) },
                    set: { _ in toggle(watch) }
                ))
            }
            Divider()
        }
        if let errorMessage { Text(errorMessage) }
        Divider()
        Button("Open Bezel", systemImage: "macwindow") {
            // Reopen the main window if it was closed; activating alone would show nothing.
            if !NSApp.windows.contains(where: { $0.isVisible && $0.identifier?.rawValue.hasPrefix(WindowID.main) == true }) {
                openWindow(id: WindowID.main)
            }
            NSApplication.shared.activate(ignoringOtherApps: true)
        }
    }

    private func toggle(_ watch: Watch) {
        do {
            try WearService.toggleToday(watch, in: context)
            Haptics.tap()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
