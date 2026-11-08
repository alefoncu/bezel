import SwiftData
import SwiftUI

/// Flat, sortable snapshot of a watch's maintenance state for the table.
struct MaintenanceRow: Identifiable, Hashable {
    let id: UUID
    let watch: Watch
    let summary: MaintenanceSummary
    let name: String
    let lastServiceSort: Date
    let nextCheckSort: Date
    let waterSort: Date
    let statusRank: Int
    let timingRank: Int

    @MainActor
    init(_ watch: Watch) {
        self.watch = watch
        id = watch.id
        summary = MaintenanceOverview.summary(for: watch)
        name = watch.displayName
        lastServiceSort = summary.lastService ?? .distantPast
        nextCheckSort = summary.nextCheckDate ?? .distantFuture
        waterSort = summary.waterResistanceCheck ?? .distantPast
        statusRank = summary.status.rank
        timingRank = [HealthStatus.attention, .good, .excellent, .unknown].firstIndex(of: summary.timingHealth) ?? 3
    }

    static func == (lhs: MaintenanceRow, rhs: MaintenanceRow) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// Every watch's maintenance state at a glance. Details for the selected watch appear in the inspector.
struct MaintenanceView: View {
    @Bindable var router: AppRouter
    @Environment(\.openWindow) private var openWindow
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)])
    private var allWatches: [Watch]
    @State private var sortOrder = [KeyPathComparator(\MaintenanceRow.statusRank), KeyPathComparator(\MaintenanceRow.name)]

    private var rows: [MaintenanceRow] {
        allWatches.filter { $0.ownershipStatus == .owned }.map(MaintenanceRow.init).sorted(using: sortOrder)
    }

    var body: some View {
        let rows = rows
        Group {
            if rows.isEmpty {
                NoWatchesView(router: router)
            } else {
                Table(rows, selection: $router.selectedWatchIDs, sortOrder: $sortOrder) {
                    TableColumn("Watch", value: \MaintenanceRow.name) { row in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(row.watch.model).lineLimit(1)
                            Text(row.watch.brand).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .width(min: 150, ideal: 200)

                    TableColumn("Status", value: \MaintenanceRow.statusRank) { row in
                        Label(row.summary.status.title, systemImage: row.summary.status.systemImage)
                            .foregroundStyle(row.summary.status == .attention ? Color.orange : .primary)
                    }
                    .width(min: 90, ideal: 110)

                    TableColumn("Last Service", value: \MaintenanceRow.lastServiceSort) { row in
                        Text(row.summary.lastService?.formatted(date: .abbreviated, time: .omitted) ?? loc("None recorded"))
                            .foregroundStyle(row.summary.lastService == nil ? .secondary : .primary)
                    }
                    .width(min: 100, ideal: 120)

                    TableColumn("Time Since Service") { row in
                        Text(row.summary.lastService.map { WatchHealthService.serviceAge(since: $0, now: .now) } ?? "—")
                    }
                    .width(min: 90, ideal: 120)

                    TableColumn("Next Check", value: \MaintenanceRow.nextCheckSort) { row in
                        if let date = row.summary.nextCheckDate {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(date.formatted(date: .abbreviated, time: .omitted))
                                Text(row.summary.nextCheckTitle ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        } else {
                            Text("None planned").foregroundStyle(.secondary)
                        }
                    }
                    .width(min: 110, ideal: 150)

                    TableColumn("Timing Status", value: \MaintenanceRow.timingRank) { row in
                        Label(row.summary.timingHealth.title, systemImage: row.summary.timingHealth.systemImage)
                            .labelStyle(.titleAndIcon)
                    }
                    .width(min: 100, ideal: 120)

                    TableColumn("Water Check", value: \MaintenanceRow.waterSort) { row in
                        Text(row.summary.waterResistanceCheck?.formatted(date: .abbreviated, time: .omitted) ?? loc("Never recorded"))
                            .foregroundStyle(row.summary.waterResistanceCheck == nil ? .secondary : .primary)
                    }
                    .width(min: 100, ideal: 130)
                }
                .contextMenu(forSelectionType: UUID.self) { ids in
                    if let id = ids.first, ids.count == 1 {
                        Button("Add Service Record…", systemImage: "wrench.and.screwdriver") { router.activeSheet = .serviceRecord(id) }
                        Button("Add Reminder…", systemImage: "bell.badge") { router.activeSheet = .reminder(id) }
                        Divider()
                        Button("Open in New Window", systemImage: "macwindow.badge.plus") { openWindow(id: WindowID.watchDetail, value: id) }
                    }
                } primaryAction: { ids in
                    for id in ids { openWindow(id: WindowID.watchDetail, value: id) }
                }
            }
        }
        .navigationSubtitle(subtitle(rows))
    }

    private func subtitle(_ rows: [MaintenanceRow]) -> String {
        let attention = rows.filter { $0.summary.status == .attention }.count
        let upcoming = rows.filter { $0.summary.status == .upcoming }.count
        var parts: [String] = []
        if attention > 0 { parts.append(String(format: loc("%lld need attention"), attention)) }
        if upcoming > 0 { parts.append(String(format: loc("%lld upcoming"), upcoming)) }
        return parts.isEmpty ? String(format: loc(rows.count == 1 ? "%lld watch" : "%lld watches"), rows.count) : parts.joined(separator: ", ")
    }
}
