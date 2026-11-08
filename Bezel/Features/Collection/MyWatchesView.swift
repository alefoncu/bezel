import SwiftData
import SwiftUI

/// The full collection: gallery or table, owned or archived.
struct MyWatchesView: View {
    @Bindable var router: AppRouter
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)])
    private var allWatches: [Watch]

    private var watches: [Watch] {
        allWatches.filter { watch in
            switch router.collectionFilter {
            case .owned: watch.ownershipStatus == .owned
            case .archived: watch.ownershipStatus == .archived || watch.ownershipStatus == .sold
            }
        }
    }

    var body: some View {
        Group {
            if watches.isEmpty {
                empty
            } else if router.viewMode == .gallery {
                ScrollView {
                    WatchGalleryView(watches: watches, router: router)
                        .padding(Spacing.xl - Spacing.s)
                }
            } else {
                WatchTableView(watches: watches, router: router)
            }
        }
        .navigationSubtitle(subtitle)
        .toolbar {
            ToolbarItem {
                Picker("Filter", selection: $router.collectionFilter) {
                    ForEach(CollectionFilter.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
                .help("Choose which watches to show")
            }
            ToolbarItem {
                Picker("View", selection: $router.viewMode) {
                    ForEach(CollectionViewMode.allCases) {
                        Label($0.title, systemImage: $0.systemImage).tag($0)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .help("Switch between gallery (⌘1) and list (⌘2)")
            }
        }
    }

    private var subtitle: String {
        String(format: loc(watches.count == 1 ? "%lld watch" : "%lld watches"), watches.count)
    }

    @ViewBuilder
    private var empty: some View {
        if router.collectionFilter == .owned {
            NoWatchesView(router: router)
        } else {
            ContentUnavailableView(
                loc("Nothing Archived"),
                systemImage: "archivebox",
                description: Text("Archived and sold watches are kept here for your records.")
            )
        }
    }
}

#if DEBUG
#Preview {
    MyWatchesView(router: AppRouter(section: .myWatches))
        .modelContainer(PersistenceController.makePreviewContainer())
        .frame(width: 900, height: 600)
}
#endif
