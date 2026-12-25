import SwiftData
import SwiftUI

/// Dedicated window for one watch; several can be open at once.
struct WatchWindowView: View {
    @Query private var matches: [Watch]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services
    @State private var router: AppRouter
    private let watchID: UUID

    init(watchID: UUID) {
        self.watchID = watchID
        _router = State(initialValue: AppRouter(pinnedTo: watchID))
        _matches = Query(filter: #Predicate<Watch> { $0.id == watchID })
    }

    var body: some View {
        Group {
            if let watch = matches.first {
                WatchDetailView(watch: watch, onAcquire: { router.pendingAcquisition = watch.id }, router: router)
                    .navigationTitle(watch.windowTitle)
            } else {
                ContentUnavailableView(
                    loc("Watch Not Found"),
                    systemImage: "clock.badge.questionmark",
                    description: Text("This watch is no longer in your collection.")
                )
            }
        }
        .frame(minWidth: 620, minHeight: 460)
        .focusedSceneValue(\.appRouter, router)
        .routerPresentations(router)
        .onAppear {
            router.modelContext = context
            router.services = services
        }
        // Archiving or selling clears the selection; here the menus must keep acting on this watch.
        .onChange(of: router.selectedWatchIDs) { _, ids in
            if ids != [watchID] { router.selectedWatchIDs = [watchID] }
        }
        // A window for a watch that no longer exists (deleted, or restored from an earlier launch) closes itself.
        .onChange(of: matches.isEmpty, initial: true) { _, isEmpty in
            if isEmpty { dismiss() }
        }
    }
}

#if DEBUG
#Preview {
    let container = PersistenceController.makePreviewContainer()
    let watch = (try? container.mainContext.fetch(FetchDescriptor<Watch>()))?.first
    return Group {
        if let watch { WatchWindowView(watchID: watch.id) }
    }
    .modelContainer(container)
    .frame(width: 900, height: 700)
}
#endif
