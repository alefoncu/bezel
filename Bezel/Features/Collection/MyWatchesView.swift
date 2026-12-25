import SwiftData
import SwiftUI

/// The full collection: gallery or table, owned or archived.
struct MyWatchesView: View {
    @Bindable var router: AppRouter
    @AppStorage(SettingsKey.preferredCurrency) private var currency = CurrencyPreference.defaultCode
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)])
    private var allWatches: [Watch]

    @AppStorage("collection.gallerySort") private var sort: GallerySort = .brand

    private var watches: [Watch] {
        let filtered = allWatches.filter { watch in
            switch router.collectionFilter {
            case .owned: watch.ownershipStatus == .owned
            case .archived: watch.ownershipStatus == .archived || watch.ownershipStatus == .sold
            }
        }
        // The table sorts by its own column headers.
        return router.viewMode == .gallery ? sort.apply(filtered) : filtered
    }

    var body: some View {
        Group {
            if watches.isEmpty && router.collectionFilter == .owned && !allWatches.contains(where: { $0.ownershipStatus != .dream }) {
                NoWatchesView(router: router)
            } else if watches.isEmpty {
                empty
            } else if router.viewMode == .gallery {
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.xl) {
                        header
                        WatchGalleryView(watches: watches, router: router)
                    }
                    .padding(Theme.margin)
                }
            } else {
                VStack(spacing: 0) {
                    header.padding(.horizontal, Theme.margin).padding(.vertical, Spacing.l)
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
                .help("Switch between gallery (⌥⌘1) and list (⌥⌘2)")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            ScreenHeader(title: loc("Watches"), eyebrow: subtitle, eyebrowIsSensitive: true)
            Rectangle().fill(Theme.ink).frame(height: 1)
            // In the smallest window the sort menu drops its label rather than squeeze the sidebar.
            ViewThatFits(in: .horizontal) {
                filterRow(labelledSort: true)
                filterRow(labelledSort: false)
            }
        }
    }

    private func filterRow(labelledSort: Bool) -> some View {
        HStack(spacing: Spacing.l) {
            CollectionScopePicker(router: router).fixedSize()
            Spacer(minLength: 0)
            if router.viewMode == .gallery {
                let picker = Picker("Sort By", selection: $sort) {
                    ForEach(GallerySort.allCases) { Text($0.title).tag($0) }
                }
                .fixedSize()
                if labelledSort { picker } else { picker.labelsHidden().help("Sort By") }
            }
        }
    }

    /// How many watches are on the page and, for the ones in the preferred currency, what they add up to.
    private var subtitle: String {
        let count = plural(watches.count, "%lld watch", "%lld watches")
        guard router.collectionFilter == .owned else { return count }
        let summary = PortfolioCalculator.summary(for: allWatches, currency: currency)
        return "\(count) · \(MoneyFormatter(currencyCode: summary.currency).string(from: summary.currentValue))"
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(Theme.margin)
            ContentUnavailableView(
                router.collectionFilter == .owned ? loc("No Watches in Your Collection") : loc("Nothing Sold or Archived"),
                systemImage: "archivebox",
                description: Text("Archived and sold watches are kept here for your records.")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

enum GallerySort: String, CaseIterable, Identifiable {
    case brand, value, gain, lastWorn

    var id: String { rawValue }

    var title: String {
        switch self {
        case .brand: loc("Brand")
        case .value: loc("Value")
        case .gain: loc("Gain/Loss")
        case .lastWorn: loc("Last Worn")
        }
    }

    @MainActor
    func apply(_ watches: [Watch]) -> [Watch] {
        switch self {
        case .brand: watches
        case .value: watches.sorted { ($0.currentEstimatedValue ?? 0) > ($1.currentEstimatedValue ?? 0) }
        case .gain: watches.sorted { ($0.gainFraction ?? -.infinity) > ($1.gainFraction ?? -.infinity) }
        case .lastWorn: watches.sorted { ($0.lastWornDate ?? .distantPast) > ($1.lastWornDate ?? .distantPast) }
        }
    }
}

/// What you own and what you used to. Wanted watches have their own place in the sidebar.
struct CollectionScopePicker: View {
    let router: AppRouter

    var body: some View {
        Picker("Show", selection: Binding(
            get: { router.collectionFilter },
            set: { filter in
                router.selectedWatchIDs = []
                router.collectionFilter = filter
                router.section = .myWatches
            }
        )) {
            Text("Owned").tag(CollectionFilter.owned)
            Text("Sold & Archived").tag(CollectionFilter.archived)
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
