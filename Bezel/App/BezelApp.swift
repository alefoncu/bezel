import AppKit
import SwiftData
import SwiftUI

@main
struct BezelApp: App {
    @NSApplicationDelegateAdaptor(BezelApplicationDelegate.self) private var appDelegate
    private let bootstrap = AppBootstrap.load()
    @AppStorage(SettingsKey.showMenuBarItem) private var showMenuBarItem = true

    var body: some Scene {
        // Main collection window.
        WindowGroup(id: WindowID.main) {
            content { RootView() }
        }
        .defaultSize(width: 1200, height: 760)
        .windowResizability(.contentMinSize)
        .commands { AppCommands() }

        // Dedicated window for a single watch; several can be open at once.
        WindowGroup(loc("Watch"), id: WindowID.watchDetail, for: UUID.self) { $watchID in
            content {
                if let watchID {
                    WatchWindowView(watchID: watchID)
                }
            }
        }
        .defaultSize(width: 780, height: 640)
        .windowResizability(.contentMinSize)
        // A watch window is opened on demand; don't bring back stale ones at launch.
        .restorationBehavior(.disabled)

        Window(loc("Bezel Help"), id: WindowID.help) {
            HelpView().appAppearance()
        }
        .defaultSize(width: 640, height: 640)
        .restorationBehavior(.disabled)

        Settings {
            content { SettingsView() }
        }

        // SwiftUI writes this binding back even when the value hasn't changed; only store real changes.
        MenuBarExtra(loc("Bezel"), systemImage: "watch.analog", isInserted: Binding(
            get: { showMenuBarItem && !AppRuntime.isRunningTests },
            set: { if showMenuBarItem != $0 { showMenuBarItem = $0 } }
        )) {
            content { MenuBarContent() }
        }
        .menuBarExtraStyle(.menu)
    }

    private static var services: AppServices {
        #if DEBUG
        if UISnapshot.isActive { return UISnapshot.services }
        #endif
        return .live
    }

    @ViewBuilder
    private func content<Content: View>(@ViewBuilder _ view: () -> Content) -> some View {
        switch bootstrap {
        case .ready(let container):
            view()
                .modelContainer(container)
                .environment(\.services, Self.services)
                .appAppearance()
        case .failed(let message):
            StoreLoadFailureView(message: message)
        }
    }
}

final class BezelApplicationDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
    }
}
