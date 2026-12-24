import SwiftData
import SwiftUI

/// Reminders and service history for one watch.
struct WatchServiceTab: View {
    let watch: Watch
    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services

    private enum SheetItem: Identifiable {
        case newRecord, editRecord(ServiceRecord), newReminder, editReminder(ServiceTask)
        var id: String {
            switch self {
            case .newRecord: "new-record"
            case .editRecord(let record): "record-\(record.id)"
            case .newReminder: "new-reminder"
            case .editReminder(let task): "reminder-\(task.id)"
            }
        }
    }

    @State private var sheet: SheetItem?
    @State private var recordToDelete: ServiceRecord?
    @State private var taskToDelete: ServiceTask?
    @State private var errorMessage: String?

    private var openTasks: [ServiceTask] {
        watch.allServiceTasks.filter { !$0.isCompleted }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }

    private var records: [ServiceRecord] { watch.allServiceRecords.sorted { $0.date > $1.date } }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxl) {
            remindersSection
            historySection
        }
        .sheet(item: $sheet) { item in
            switch item {
            case .newRecord: ServiceRecordSheet(watch: watch)
            case .editRecord(let record): ServiceRecordSheet(watch: watch, record: record)
            case .newReminder: ReminderSheet(watch: watch)
            case .editReminder(let task): ReminderSheet(watch: watch, task: task)
            }
        }
        .confirmationDialog("Delete this service record?", isPresented: Binding(get: { recordToDelete != nil }, set: { if !$0 { recordToDelete = nil } }), titleVisibility: .visible) {
            Button("Delete", role: .destructive) { deleteRecord() }
        } message: {
            Text("Documents attached to it are kept. This can't be undone.")
        }
        .confirmationDialog("Delete this reminder?", isPresented: Binding(get: { taskToDelete != nil }, set: { if !$0 { taskToDelete = nil } }), titleVisibility: .visible) {
            Button("Delete", role: .destructive) { deleteTask() }
        }
        .alert("Couldn't Update", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: Reminders

    private var remindersSection: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            HStack {
                Text("Reminders").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Add Reminder…", systemImage: "bell.badge") { sheet = .newReminder }
            }
            if openTasks.isEmpty {
                Text("No reminders. Add one to be told when a service or water resistance test is due.")
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(openTasks, id: \.id) { task in
                        reminderRow(task)
                        if task.id != openTasks.last?.id { Divider() }
                    }
                }
            }
        }
    }

    private func reminderRow(_ task: ServiceTask) -> some View {
        let overdue = (task.dueDate ?? .distantFuture) < .now
        return HStack(alignment: .firstTextBaseline, spacing: Spacing.m) {
            Image(systemName: overdue ? "exclamationmark.triangle.fill" : "bell")
                .foregroundStyle(overdue ? Color.orange : .secondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(task.title)
                Text(reminderDetail(task, overdue: overdue))
                    .font(.caption).foregroundStyle(overdue ? .orange : .secondary)
            }
            Spacer()
            Button("Mark Done") { complete(task) }
                .buttonStyle(.borderless)
        }
        .padding(.vertical, Spacing.s)
        .contentShape(.rect)
        .contextMenu {
            Button("Mark Done", systemImage: "checkmark.circle") { complete(task) }
            Button("Edit…", systemImage: "pencil") { sheet = .editReminder(task) }
            Button("Delete…", systemImage: "trash", role: .destructive) { taskToDelete = task }
        }
        .accessibilityElement(children: .combine)
    }

    private func reminderDetail(_ task: ServiceTask, overdue: Bool) -> String {
        var parts: [String] = []
        if let due = task.dueDate {
            parts.append(locf(overdue ? "Overdue since %@" : "Due %@", due.formatted(date: .abbreviated, time: .omitted)))
        } else {
            parts.append(loc("No due date"))
        }
        if let months = task.repeatIntervalMonths { parts.append(plural(months, "repeats every %lld month", "repeats every %lld months")) }
        return parts.joined(separator: " · ")
    }

    // MARK: History

    private var historySection: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            HStack {
                Text("Service History").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Add Service Record…", systemImage: "plus") { sheet = .newRecord }
            }
            if records.isEmpty {
                VStack(spacing: Spacing.s) {
                    Image(systemName: "wrench.and.screwdriver").font(.title).foregroundStyle(.secondary)
                    Text("No service history recorded.").font(.headline).accessibilityAddTraits(.isHeader)
                    Text("Record services, polishes and checks to keep a complete history.")
                        .foregroundStyle(.secondary)
                    Button("Add Service Record") { sheet = .newRecord }
                }
                .frame(maxWidth: .infinity, minHeight: 160)
                .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 12))
            } else {
                VStack(spacing: 0) {
                    ForEach(records, id: \.id) { record in
                        recordRow(record)
                        if record.id != records.last?.id { Divider() }
                    }
                }
            }
        }
    }

    private func recordRow(_ record: ServiceRecord) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(record.serviceType.title).fontWeight(.medium)
                if !record.serviceProvider.isEmpty { Text(record.serviceProvider).foregroundStyle(.secondary) }
                Spacer()
                if let cost = record.cost {
                    Text(MoneyFormatter(currencyCode: record.currency).string(from: cost)).monospacedDigit().sensitive()
                }
                Text(record.date.formatted(date: .abbreviated, time: .omitted))
                    .foregroundStyle(.secondary).monospacedDigit()
            }
            if !work(of: record).isEmpty {
                Text(work(of: record)).font(.caption).foregroundStyle(.secondary)
            }
            if !record.descriptionText.isEmpty { Text(record.descriptionText).font(.callout) }
            if !record.partsReplaced.isEmpty {
                Text("Parts: " + record.partsReplaced.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary)
            }
            if let count = record.documents?.count, count > 0 {
                Label(plural(count, "%lld document attached", "%lld documents attached"), systemImage: "paperclip")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let warranty = record.warrantyExpiration {
                Text("Warranty until \(warranty.formatted(date: .abbreviated, time: .omitted))").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, Spacing.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .onTapGesture(count: 2) { sheet = .editRecord(record) }
        .accessibilityAction(named: loc("Edit")) { sheet = .editRecord(record) }
        .contextMenu {
            Button("Edit…", systemImage: "pencil") { sheet = .editRecord(record) }
            Button("Delete…", systemImage: "trash", role: .destructive) { recordToDelete = record }
        }
    }

    private func work(of record: ServiceRecord) -> String {
        [
            record.movementServiced ? loc("Movement serviced") : nil,
            record.timingAdjusted ? loc("Timing adjusted") : nil,
            record.waterResistanceTested ? loc("Water resistance tested") : nil,
            record.casePolished ? loc("Case polished") : nil,
            record.braceletPolished ? loc("Bracelet polished") : nil,
        ].compactMap { $0 }.joined(separator: " · ")
    }

    // MARK: Actions

    private func complete(_ task: ServiceTask) {
        Task {
            do { try await ReminderService.complete(task, in: context, scheduler: services.notifications) }
            catch { errorMessage = error.localizedDescription }
        }
    }

    private func deleteTask() {
        guard let task = taskToDelete else { return }
        taskToDelete = nil
        Task {
            do { try await ReminderService.delete(task, in: context, scheduler: services.notifications) }
            catch { errorMessage = error.localizedDescription }
        }
    }

    private func deleteRecord() {
        guard let record = recordToDelete else { return }
        recordToDelete = nil
        do { try ServiceRecordEditor.delete(record, in: context) } catch { errorMessage = error.localizedDescription }
    }
}
