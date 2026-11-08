import SwiftData
import SwiftUI

/// Adds or edits a service reminder. Intervals are suggestions the owner can change freely.
struct ReminderSheet: View {
    let watch: Watch
    let task: ServiceTask?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.services) private var services

    @State private var kind: ServiceTaskKind
    @State private var title: String
    @State private var dueDate: Date
    @State private var repeats: Bool
    @State private var repeatMonths: Int
    @State private var notes: String
    @State private var isSaving = false
    @State private var message: String?
    @State private var errorMessage: String?

    init(watch: Watch, task: ServiceTask? = nil) {
        self.watch = watch
        self.task = task
        let initialKind = task?.kind ?? .waterResistanceTest
        _kind = State(initialValue: initialKind)
        _title = State(initialValue: task?.title ?? "")
        let months = ReminderService.suggestedMonths(for: initialKind) ?? 12
        _dueDate = State(initialValue: task?.dueDate ?? Calendar.current.date(byAdding: .month, value: months, to: .now) ?? .now)
        _repeats = State(initialValue: task?.repeatIntervalMonths != nil)
        _repeatMonths = State(initialValue: task?.repeatIntervalMonths ?? months)
        _notes = State(initialValue: task?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Reminder", selection: $kind) {
                        ForEach(ServiceTaskKind.allCases, id: \.self) { Text($0 == .custom ? loc("Custom") : $0.title).tag($0) }
                    }
                    TextField("Title", text: $title, prompt: Text(ReminderService.defaultTitle(for: kind).nilIfBlank ?? loc("Required for a custom reminder")))
                    DatePicker("Due", selection: $dueDate, displayedComponents: .date)
                    if kind != .warrantyExpiration {
                        Toggle("Repeat", isOn: $repeats)
                        if repeats {
                            Stepper("Every \(repeatMonths) \(repeatMonths == 1 ? "month" : "months")", value: $repeatMonths, in: 1...240)
                        }
                    }
                } footer: {
                    if let suggestion = ReminderService.suggestedMonths(for: kind), kind != .custom {
                        Text("Suggestion: about every \(suggestion) months. Intervals are your call; follow your watchmaker's or the manufacturer's advice.")
                    } else {
                        Text("You'll be notified before the due date if notifications are allowed.")
                    }
                }
                Section("Notes") {
                    TextField("Notes", text: $notes, axis: .vertical).lineLimit(1...5).labelsHidden()
                }
            }
            .formStyle(.grouped)
            .navigationTitle(task == nil ? loc("New Reminder") : loc("Edit Reminder"))
            .navigationSubtitle(watch.displayName)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(task == nil ? loc("Add") : loc("Save")) { Task { await save() } }
                        .keyboardShortcut(.defaultAction)
                        .disabled(isSaving || (kind == .custom && title.trimmed.isEmpty))
                }
            }
            .onChange(of: kind) { _, new in
                guard task == nil else { return }
                if let months = ReminderService.suggestedMonths(for: new) {
                    repeatMonths = months
                    dueDate = Calendar.current.date(byAdding: .month, value: months, to: .now) ?? dueDate
                }
                repeats = false
            }
            .alert("Reminder Saved", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil; dismiss() } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
            .alert("Couldn't Save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .frame(minWidth: 460, idealWidth: 500, minHeight: 360)
        .nativeDialogTouchBar("reminder", confirmTitle: task == nil ? loc("Add") : loc("Save"),
                              canConfirm: !isSaving && !(kind == .custom && title.trimmed.isEmpty) &&
                                  message == nil && errorMessage == nil,
                              cancel: { dismiss() }, confirm: { Task { await save() } })
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        let months = (repeats && kind != .warrantyExpiration) ? repeatMonths : nil
        do {
            let outcome: ReminderOutcome
            if let task {
                outcome = try await ReminderService.update(task, kind: kind, title: title, dueDate: dueDate, repeatMonths: months,
                                                           notes: notes, in: context, scheduler: services.notifications)
            } else {
                outcome = try await ReminderService.create(kind: kind, title: title, dueDate: dueDate, repeatMonths: months,
                                                           notes: notes, for: watch, in: context, scheduler: services.notifications).outcome
            }
            if let text = Self.explanation(for: outcome) { message = text } else { dismiss() }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Plain-language note when the reminder is saved but no notification will be shown.
    static func explanation(for outcome: ReminderOutcome) -> String? {
        switch outcome {
        case .scheduled, .noDueDate: nil
        case .alreadyPast: loc("This date has already passed, so no notification is scheduled. The reminder is shown as overdue in the app.")
        case .disabledInSettings: loc("Service reminder notifications are turned off in Settings, so you won't be notified. The reminder is saved and shown in the app.")
        case .notAuthorized: loc("Notifications are off for Bezel, so you won't be alerted. The reminder is saved and shown in the app. You can allow notifications in System Settings.")
        }
    }
}

struct ReminderHost: View {
    @Query private var matches: [Watch]

    init(watchID: UUID) {
        _matches = Query(filter: #Predicate<Watch> { $0.id == watchID })
    }

    var body: some View {
        if let watch = matches.first {
            ReminderSheet(watch: watch)
        } else {
            ContentUnavailableView("Watch Not Found", systemImage: "clock.badge.questionmark").frame(minWidth: 360, minHeight: 240)
        }
    }
}
