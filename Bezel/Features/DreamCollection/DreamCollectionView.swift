import SwiftData
import SwiftUI

enum DreamSort: String, CaseIterable, Identifiable {
    case distanceToTarget, dateAdded, brand

    var id: String { rawValue }

    var title: String {
        switch self {
        case .distanceToTarget: loc("Closest to Target")
        case .dateAdded: loc("Date Added")
        case .brand: loc("Brand")
        }
    }
}

/// The wish list: watches you'd like next, with their price history and targets. Not a marketplace:
/// there are no listings, dealers or purchase links.
struct DreamCollectionView: View {
    @Bindable var router: AppRouter
    @Query private var allWatches: [Watch]
    @AppStorage(SettingsKey.dreamSort) private var sort: DreamSort = .distanceToTarget

    private var dreams: [Watch] {
        let all = allWatches.filter { $0.ownershipStatus == .dream }
        switch sort {
        case .distanceToTarget: return all.sorted { $0.dreamDistanceSort < $1.dreamDistanceSort }
        case .dateAdded: return all.sorted { ($0.dreamMetadata?.dateAdded ?? .distantPast) > ($1.dreamMetadata?.dateAdded ?? .distantPast) }
        case .brand: return all.sorted { $0.displayName < $1.displayName }
        }
    }

    var body: some View {
        let dreams = dreams
        Group {
            if dreams.isEmpty {
                ContentUnavailableView {
                    Label("No Dream Watches", systemImage: "sparkles")
                } description: {
                    Text("Build the collection you want next. Track what each watch is worth and the price you're waiting for.")
                } actions: {
                    Button("Add Dream Watch") { router.perform(.addDreamWatch) }.buttonStyle(.cabinetPrimary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.xl) {
                        ScreenHeader(title: loc("Wanted"), eyebrow: plural(dreams.count, "%lld watch", "%lld watches"))
                        LazyVStack(spacing: 0) {
                            ForEach(dreams, id: \.id) { watch in
                                Hairline()
                                DreamCard(watch: watch, isSelected: router.selectedWatchIDs.contains(watch.id))
                                    .onTapGesture { router.open(watch.id) }
                                    .accessibilityAddTraits(.isButton)
                                    .accessibilityAction { router.open(watch.id) }
                                    .contextMenu {
                                        DreamContextMenu(ids: router.selectedWatchIDs.contains(watch.id) ? router.selectedWatchIDs : [watch.id], router: router)
                                    }
                            }
                            Hairline()
                        }
                        .focusable()
                        .focusEffectDisabled()
                        .onMoveCommand { move($0, in: dreams) }
                        .onKeyPress(.return) {
                            guard let id = router.selectedWatchID else { return .ignored }
                            router.open(id)
                            return .handled
                        }
                    }
                    .padding(Theme.margin)
                    .frame(maxWidth: 1100, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .cabinetBackground()
        .toolbar {
            ToolbarItem {
                Picker("Sort", selection: $sort) {
                    ForEach(DreamSort.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
                .help("Sort dream watches")
            }
        }
    }

    private func move(_ direction: MoveCommandDirection, in dreams: [Watch]) {
        let ids = dreams.map(\.id)
        guard !ids.isEmpty else { return }
        let current = router.selectedWatchID.flatMap { ids.firstIndex(of: $0) }
        switch direction {
        case .left, .up: router.selectedWatchIDs = [ids[max((current ?? 1) - 1, 0)]]
        case .right, .down: router.selectedWatchIDs = [ids[min((current ?? -1) + 1, ids.count - 1)]]
        @unknown default: break
        }
    }
}

struct DreamContextMenu: View {
    let ids: Set<UUID>
    let router: AppRouter
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        if !ids.isEmpty {
            Button("Open in New Window", systemImage: "macwindow.badge.plus") {
                for id in ids { openWindow(id: WindowID.watchDetail, value: id) }
            }
            Button("Open", systemImage: "arrow.forward.circle") {
                if let id = ids.first { router.open(id) }
            }
            .disabled(ids.count != 1)
            Hairline()
            Button("Record Valuation…", systemImage: "chart.line.uptrend.xyaxis") {
                if let id = ids.first { router.activeSheet = .recordValuation(id) }
            }
            .disabled(ids.count != 1)
            Button("Edit…", systemImage: "pencil") {
                if let id = ids.first { router.activeSheet = .editWatch(id) }
            }
            .disabled(ids.count != 1)
            Button("Move to My Watches…", systemImage: "arrow.right.circle") {
                router.pendingAcquisition = ids.first
            }
            .disabled(ids.count != 1)
            Hairline()
            Button("Delete…", systemImage: "trash", role: .destructive) { router.requestDelete(ids) }
        }
    }
}
