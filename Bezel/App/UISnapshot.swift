#if DEBUG
import AppKit
import SwiftData
import SwiftUI

/// Debug-only helper for design review: `BEZEL_SCREEN=<name>` opens the app on that screen with a
/// throwaway in-memory sample collection, so screenshots never touch the user's own data.
/// Used by `scripts/capture.sh`.
enum UISnapshot {
    static let screen = ProcessInfo.processInfo.environment["BEZEL_SCREEN"]
    static var isActive: Bool { screen != nil }

    static let folder = URL.temporaryDirectory.appending(path: "bezel-snapshot-\(ProcessInfo.processInfo.processIdentifier)", directoryHint: .isDirectory)

    static var services: AppServices {
        var services = AppServices.live
        services.documents = FileDocumentStorage(directory: folder.appending(path: "Documents"))
        services.imageStorage = FileImageStorage(directory: folder.appending(path: "Images"))
        services.notifications = NoopNotificationScheduler()
        return services
    }

    @MainActor
    static func makeContainer() throws -> ModelContainer {
        let container = try PersistenceController.makeInMemoryContainer()
        if screen != "empty" {
            try SampleData.populate(container.mainContext,
                                    documentStorage: FileDocumentStorage(directory: folder.appending(path: "Documents")))
        }
        return container
    }

    /// The detail tab to start on, for `detail-<tab>` screens.
    static var detailTab: WatchDetailTab? {
        guard let screen, screen.hasPrefix("detail-") else { return nil }
        return WatchDetailTab(rawValue: String(screen.dropFirst("detail-".count)))
    }

    @MainActor
    static func apply(to router: AppRouter, context: ModelContext) {
        guard let screen else { return }
        let watches = (try? context.fetch(FetchDescriptor<Watch>(sortBy: [SortDescriptor(\.brand), SortDescriptor(\.model)]))) ?? []
        let owned = watches.filter { $0.ownershipStatus == .owned }
        let featured = owned.first { $0.reference.hasPrefix("310.30") } ?? owned.first
        let dream = watches.first { $0.ownershipStatus == .dream }

        resizeMainWindow()

        switch screen {
        case "today", "empty": router.section = .overview
        case "watches": router.section = .myWatches; router.viewMode = .gallery
        case "list": router.section = .myWatches; router.viewMode = .list
        case "dream": router.section = .dreamCollection
        case "care": router.section = .maintenance
        case "documents": router.section = .documents
        case "insights": router.section = .insights
        case "timing": router.section = .timing; router.timingWatchID = featured?.id
        case "search": router.searchText = "Rolex"
        case "settings", "help": break
        case "detail-overview", "detail-value", "detail-care", "detail-files":
            router.section = .myWatches
            if let featured { router.open(featured.id) }
        case "detail-dream":
            router.section = .dreamCollection
            if let dream { router.open(dream.id) }
        default:
            router.section = .myWatches
            guard let featured else { return }
            let sheet: AppSheet? = switch screen {
            case "sheet-add": .addWatch
            case "sheet-edit": .editWatch(featured.id)
            case "sheet-timing": .timing(featured.id)
            case "sheet-service": .serviceRecord(featured.id)
            case "sheet-valuation": .recordValuation(featured.id)
            case "sheet-reminder": .reminder(featured.id)
            case "sheet-wear": .wearLog(featured.id)
            case "sheet-dream": .addDream
            case "sheet-compare": .compare
            default: nil
            }
            router.selectedWatchIDs = screen == "sheet-compare" ? Set(owned.prefix(3).map(\.id)) : [featured.id]
            router.activeSheet = sheet
        }
    }

    /// Brings a secondary window (Settings, Help) in front of the floating main window.
    @MainActor
    static func raiseSecondaryWindows(besides main: NSWindow?) {
        for window in NSApp.windows where window.isVisible && window.styleMask.contains(.titled) && window !== main {
            window.level = .modalPanel
            window.setFrameOrigin(NSPoint(x: 80, y: 80))
            window.makeKeyAndOrderFront(nil)
        }
        main?.orderOut(nil)
    }

    @MainActor
    private static func resizeMainWindow() {
        let size = ProcessInfo.processInfo.environment["BEZEL_SIZE"]?.split(separator: "x").compactMap { Double($0) } ?? [1280, 820]
        NSApp.activate(ignoringOtherApps: true)
        for window in NSApp.windows where window.styleMask.contains(.titled) && !(window is NSPanel) {
            window.setFrame(NSRect(x: 40, y: 60, width: size[0], height: size[1]), display: true)
            window.level = .floating
            window.makeKeyAndOrderFront(nil)
        }
    }
}
#endif
