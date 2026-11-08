import SwiftData
import SwiftUI

enum DreamSort: String, CaseIterable, Identifiable {
    case priority, distanceToTarget, dateAdded, brand

    var id: String { rawValue }

    var title: String {
        switch self {
        case .priority: loc("Priority")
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
    @Environment(\.openWindow) private var openWindow
    @Query private var allWatches: [Watch]
    @AppStorage(SettingsKey.dreamSort) private var sort: DreamSort = .priority

    private let columns = [GridItem(.adaptive(minimum: 250, maximum: 340), spacing: Spacing.l, alignment: .top)]

    private var dreams: [Watch] {
        let all = allWatches.filter { $0.ownershipStatus == .dream }
        switch sort {
        case .priority:
            return all.sorted {
                let a = rank($0.dreamMetadata?.priority), b = rank($1.dreamMetadata?.priority)
                return a != b ? a < b : $0.displayName < $1.displayName
            }
        case .distanceToTarget: return all.sorted { $0.dreamDistanceSort < $1.dreamDistanceSort }
        case .dateAdded: return all.sorted { ($0.dreamMetadata?.dateAdded ?? .distantPast) > ($1.dreamMetadata?.dateAdded ?? .distantPast) }
        case .brand: return all.sorted { $0.displayName < $1.displayName }
        }
    }

    private func rank(_ priority: DreamPriority?) -> Int {
        switch priority {
        case .high: 0
        case .medium, nil: 1
        case .low: 2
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
                    Button("Add Dream Watch") { router.perform(.addDreamWatch) }.buttonStyle(.borderedProminent)
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, alignment: .leading, spacing: Spacing.l) {
                        ForEach(dreams, id: \.id) { watch in
                            DreamCard(watch: watch, isSelected: router.selectedWatchIDs.contains(watch.id))
                                .onTapGesture(count: 2) { openWindow(id: WindowID.watchDetail, value: watch.id) }
                                .onTapGesture { router.selectedWatchIDs = [watch.id] }
                                .accessibilityAddTraits(.isButton)
                                .accessibilityAction { router.selectedWatchIDs = [watch.id] }
                                .accessibilityAction(named: loc("Open in New Window")) { openWindow(id: WindowID.watchDetail, value: watch.id) }
                                .contextMenu {
                                    DreamContextMenu(ids: router.selectedWatchIDs.contains(watch.id) ? router.selectedWatchIDs : [watch.id], router: router)
                                }
                        }
                    }
                    .padding(Spacing.xl - Spacing.s)
                    .focusable()
                    .focusEffectDisabled()
                    .onMoveCommand { move($0, in: dreams) }
                    .onKeyPress(.return) {
                        guard let id = router.selectedWatchID else { return .ignored }
                        openWindow(id: WindowID.watchDetail, value: id)
                        return .handled
                    }
                }
            }
        }
        .navigationSubtitle(String(format: loc(dreams.count == 1 ? "%lld watch" : "%lld watches"), dreams.count))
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
            Button("Show Inspector", systemImage: "sidebar.trailing") {
                router.selectedWatchIDs = ids
                router.isInspectorPresented = true
            }
            Divider()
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
            Divider()
            Button("Delete…", systemImage: "trash", role: .destructive) { router.requestDelete(ids) }
        }
    }
}
