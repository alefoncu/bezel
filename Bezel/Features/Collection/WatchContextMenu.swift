import SwiftUI

/// Shared right-click menu for gallery cards and table rows.
struct WatchContextMenu: View {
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
            Button("Start Timing Session", systemImage: "gauge.with.needle") {
                if let id = ids.first { router.activeSheet = .timing(id) }
            }
            .disabled(ids.count != 1)
            Button("Wear Today", systemImage: "checkmark.circle") { router.wearToday(ids) }
            Button("Add Service Record…", systemImage: "wrench.and.screwdriver") {
                if let id = ids.first { router.activeSheet = .serviceRecord(id) }
            }
            .disabled(ids.count != 1)

            Divider()
            Button("Edit…", systemImage: "pencil") {
                if let id = ids.first { router.activeSheet = .editWatch(id) }
            }
            .disabled(ids.count != 1)

            Button("Record Valuation…", systemImage: "chart.line.uptrend.xyaxis") {
                if let id = ids.first { router.activeSheet = .recordValuation(id) }
            }
            .disabled(ids.count != 1)

            if router.collectionFilter == .archived {
                Button("Restore to Collection", systemImage: "arrow.uturn.backward") {
                    router.setArchived(false, ids: ids)
                }
            } else {
                Button("Archive", systemImage: "archivebox") {
                    router.setArchived(true, ids: ids)
                }
            }
            Button("Delete…", systemImage: "trash", role: .destructive) {
                router.requestDelete(ids)
            }
        }
    }
}
