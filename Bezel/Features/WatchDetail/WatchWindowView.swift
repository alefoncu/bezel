import SwiftData
import SwiftUI

/// Dedicated window for one watch; several can be open at once.
struct WatchWindowView: View {
    @Query private var matches: [Watch]
    @Environment(\.dismiss) private var dismiss

    init(watchID: UUID) {
        _matches = Query(filter: #Predicate<Watch> { $0.id == watchID })
    }

    var body: some View {
        Group {
            if let watch = matches.first {
                WatchDetailView(watch: watch)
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
