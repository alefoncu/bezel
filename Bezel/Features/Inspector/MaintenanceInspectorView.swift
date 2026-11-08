import SwiftUI

/// Inspector for the Maintenance section: why a watch has its status, and quick actions.
struct MaintenanceInspectorView: View {
    let watch: Watch
    let router: AppRouter
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let summary = MaintenanceOverview.summary(for: watch)
        let tasks = watch.allServiceTasks.filter { !$0.isCompleted }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
        let records = watch.allServiceRecords.sorted { $0.date > $1.date }

        Form {
            Section {
                VStack(alignment: .leading, spacing: 2) {
                    Text(watch.brand.uppercased()).font(.caption).foregroundStyle(.secondary)
                    Text(watch.model).font(.title3.weight(.semibold))
                }
                Label(summary.status.title, systemImage: summary.status.systemImage)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(summary.status == .attention ? Color.orange : .primary)
                ForEach(summary.reasons, id: \.self) { Text($0).font(.callout).foregroundStyle(.secondary) }
                if summary.reasons.isEmpty {
                    Text("Nothing needs attention.").font(.callout).foregroundStyle(.secondary)
                }
            }

            Section("Reminders") {
                if tasks.isEmpty {
                    Text("None").foregroundStyle(.secondary)
                } else {
                    ForEach(tasks.prefix(4), id: \.id) { task in
                        LabeledContent(task.title, value: task.dueDate.map { $0.formatted(date: .abbreviated, time: .omitted) } ?? loc("No date"))
                    }
                }
            }

            Section("Recent Service") {
                if records.isEmpty {
                    Text("No service history recorded.").foregroundStyle(.secondary)
                } else {
                    ForEach(records.prefix(3), id: \.id) { record in
                        LabeledContent(record.serviceType.title, value: record.date.formatted(date: .abbreviated, time: .omitted))
                    }
                }
            }

            Section {
                Button("Add Service Record…", systemImage: "wrench.and.screwdriver") { router.activeSheet = .serviceRecord(watch.id) }
                Button("Add Reminder…", systemImage: "bell.badge") { router.activeSheet = .reminder(watch.id) }
                Button("Open in New Window", systemImage: "macwindow.badge.plus") { openWindow(id: WindowID.watchDetail, value: watch.id) }
            }
        }
        .formStyle(.grouped)
    }
}
