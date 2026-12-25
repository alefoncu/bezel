import SwiftUI

/// The sheets, confirmations and errors a router asks for. Every window with a router shows its own.
private struct RouterPresentations: ViewModifier {
    @Bindable var router: AppRouter

    func body(content: Content) -> some View {
        content
        .sheet(item: $router.activeSheet) { sheet in
            switch sheet {
            case .addWatch: AddWatchSheet { router.reveal($0) }
            case .editWatch(let id): EditWatchSheet(watchID: id)
            case .recordValuation(let id): RecordValuationHost(watchID: id)
            case .timing(let id): TimingSyncHost(watchID: id)
            case .serviceRecord(let id): ServiceRecordHost(watchID: id)
            case .reminder(let id): ReminderHost(watchID: id)
            case .addDream: DreamWatchSheet()
            case .wearLog(let id): WearLogHost(watchID: id)
            case .compare: CompareWatchesSheet(preselected: router.selectedWatchIDs)
            }
        }
        .confirmationDialog(
            deletionTitle,
            isPresented: Binding(get: { !router.pendingDeletion.isEmpty }, set: { if !$0 { router.pendingDeletion = [] } }),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { router.confirmDeletion() }
        } message: {
            Text("This permanently deletes the watch with its valuations, timing, service history and documents. This can't be undone.")
        }
        .confirmationDialog(
            loc("Move this watch to My Watches?"),
            isPresented: Binding(get: { router.pendingAcquisition != nil }, set: { if !$0 { router.pendingAcquisition = nil } }),
            titleVisibility: .visible
        ) {
            Button("Move to My Watches") { router.confirmAcquisition() }
        } message: {
            Text("It joins your collection with its price history. Its target and alerts are removed, and you can add the purchase details next.")
        }
        .alert(
            loc("Something Went Wrong"),
            isPresented: Binding(get: { router.errorMessage != nil }, set: { if !$0 { router.errorMessage = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(router.errorMessage ?? "")
        }
    }

    private var deletionTitle: String {
        router.pendingDeletion.count == 1 ? loc("Delete this watch?") : plural(router.pendingDeletion.count, "Delete %lld watch?", "Delete %lld watches?")
    }
}

extension View {
    func routerPresentations(_ router: AppRouter) -> some View {
        modifier(RouterPresentations(router: router))
    }
}
