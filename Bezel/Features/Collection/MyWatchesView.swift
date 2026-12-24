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
                    VStack(alignment: .leading, spacing: Spacing.l + 2) {
                        header
                        WatchGalleryView(watches: watches, router: router)
                    }
                    .padding(Spacing.xl)
                }
            } else {
                VStack(spacing: 0) {
                    header.padding(.horizontal, Spacing.xl).padding(.vertical, Spacing.l)
                    WatchTableView(watches: watches, router: router)
                }
            }
        }
        .cabinetBackground()
        .toolbar {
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

    private var header: some View {
        ScreenHeader(title: loc("Watches"), eyebrow: subtitle) {
            CollectionScopePicker(router: router).fixedSize()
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
            VStack(spacing: 0) {
                header.padding(Spacing.xl)
                ContentUnavailableView(
                    loc("Nothing Archived"),
                    systemImage: "archivebox",
                    description: Text("Archived and sold watches are kept here for your records.")
                )
                .frame(maxHeight: .infinity)
            }
        }
    }
}

/// Owned, wanted and sold watches are one place; wanted ones have their own layout.
struct CollectionScopePicker: View {
    let router: AppRouter

    private enum Scope: Hashable { case owned, wanted, sold }

    var body: some View {
        Picker("Show", selection: Binding(
            get: { router.section == .dreamCollection ? Scope.wanted : router.collectionFilter == .owned ? .owned : .sold },
            set: { scope in
                router.selectedWatchIDs = []
                if scope != .wanted { router.collectionFilter = scope == .owned ? .owned : .archived }
                router.section = scope == .wanted ? .dreamCollection : .myWatches
            }
        )) {
            Text("Owned").tag(Scope.owned)
            Text("Wanted").tag(Scope.wanted)
            Text("Sold").tag(Scope.sold)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }
}

#if DEBUG
#Preview {
    MyWatchesView(router: AppRouter(section: .myWatches))
        .modelContainer(PersistenceController.makePreviewContainer())
        .frame(width: 900, height: 600)
}
#endif
