import SwiftData
import SwiftUI

/// Result of opening the data store at launch. A failure is shown to the user; the app never
/// falls back to a throwaway store, which would silently discard what they enter.
enum AppBootstrap {
    case ready(ModelContainer)
    case failed(String)

    /// The one store container for the process. App Intents and the menu bar item use it too, so every
    /// part of the app sees the same data.
    @MainActor private(set) static var shared: ModelContainer?

    @MainActor
    static func container() throws -> ModelContainer {
        if let shared { return shared }
        #if DEBUG
        let container = try UISnapshot.isActive ? UISnapshot.makeContainer() : PersistenceController.makeAppContainer()
        #else
        let container = try PersistenceController.makeAppContainer()
        #endif
        shared = container
        return container
    }

    @MainActor
    static func load() -> AppBootstrap {
        do {
            return .ready(try container())
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}

struct StoreLoadFailureView: View {
    let message: String

    var body: some View {
        ContentUnavailableView {
            Label("Your collection couldn't be opened", systemImage: "externaldrive.badge.exclamationmark")
        } description: {
            Text("Nothing has been changed or deleted. Quit and reopen the app; if the problem continues, restore from a backup.\n\n\(message)")
        } actions: {
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
        .frame(minWidth: 480, minHeight: 320)
    }
}
