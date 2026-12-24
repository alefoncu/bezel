import SwiftUI

/// Adaptive grid of watch cards with click-to-open and keyboard movement.
struct WatchGalleryView: View {
    let watches: [Watch]
    @Bindable var router: AppRouter

    private let columns = [GridItem(.adaptive(minimum: 210, maximum: 300), spacing: Spacing.l, alignment: .top)]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: Spacing.l) {
            ForEach(watches, id: \.id) { watch in
                MotionReader { allowed in
                    WatchCard(watch: watch, isSelected: router.selectedWatchIDs.contains(watch.id))
                        .scrollTransition(.animated(.smooth).threshold(.visible(0.85))) { content, phase in
                            content
                                .opacity(allowed && !phase.isIdentity ? 0.55 : 1)
                                .scaleEffect(allowed && !phase.isIdentity ? 0.96 : 1)
                        }
                }
                    .onTapGesture { router.open(watch.id) }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { router.open(watch.id) }
                    .contextMenu {
                        WatchContextMenu(ids: contextIDs(for: watch), router: router)
                    }
            }
        }
        .focusable()
        .focusEffectDisabled()
        .onMoveCommand(perform: move)
        .onDeleteCommand(perform: router.selectedWatchIDs.isEmpty ? nil : { router.requestDeleteSelection() })
        .onKeyPress(.return) {
            guard let id = router.selectedWatchID else { return .ignored }
            router.open(id)
            return .handled
        }
    }

    /// Right-clicking inside a multi-selection acts on all of it; elsewhere, on the clicked watch.
    private func contextIDs(for watch: Watch) -> Set<UUID> {
        router.selectedWatchIDs.contains(watch.id) ? router.selectedWatchIDs : [watch.id]
    }

    private func move(_ direction: MoveCommandDirection) {
        guard !watches.isEmpty else { return }
        let ids = watches.map(\.id)
        let current = router.selectedWatchID.flatMap { ids.firstIndex(of: $0) }
        let next: Int
        switch direction {
        case .left, .up: next = max((current ?? 1) - 1, 0)
        case .right, .down: next = min((current ?? -1) + 1, ids.count - 1)
        @unknown default: return
        }
        router.selectedWatchIDs = [ids[next]]
    }
}
