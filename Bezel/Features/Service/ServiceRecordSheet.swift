import SwiftData
import SwiftUI

/// Adds or edits a service record. Saving can also mark matching reminders done and set a warranty reminder.
struct ServiceRecordSheet: View {
    let watch: Watch
    let record: ServiceRecord?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.services) private var services

    @State private var draft: ServiceRecordDraft
    @State private var showsDetails: Bool
    @State private var skippedReminderIDs: Set<UUID> = []
    @State private var remindBeforeWarranty = true
    @State private var pendingFiles: [URL] = []
    @State private var attachmentType: DocumentType = .serviceInvoice
    @State private var isAttaching = false
    @State private var attachFailure: String?
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(watch: Watch, record: ServiceRecord? = nil) {
        self.watch = watch
        self.record = record
        _draft = State(initialValue: record.map(ServiceRecordDraft.init(record:)) ?? ServiceRecordDraft(for: watch))
        // Editing shows everything that was recorded; a new record starts with the four essentials.
        _showsDetails = State(initialValue: record != nil)
    }

    private var matchingReminders: [ServiceTask] {
        ServiceRecordEditor.matchingOpenReminders(for: draft, on: watch)
    }

    var body: some View {
        NavigationStack {
            Form {
                InvoiceReaderSection { extracted, url in
                    ServiceInvoiceExtractor.apply(extracted, to: &draft)
                    if !pendingFiles.contains(url) { pendingFiles.append(url) }
                    // What the reader filled in has to be checked, so show it.
                    showsDetails = true
                }

                Section("Service") {
                    Picker("Type", selection: $draft.serviceType) {
                        ForEach(ServiceType.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    DatePicker("Date", selection: $draft.date, in: ...Date.now, displayedComponents: .date)
                    TextField("Service Provider", text: $draft.serviceProvider, prompt: Text("Optional"))
                    LabeledContent("Cost") {
                        TextField("Cost", value: $draft.cost, format: .number, prompt: Text("Amount"))
                            .labelsHidden()
                            .textFieldStyle(.roundedBorder)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 130)
                        Picker("Currency", selection: $draft.currency) {
                            ForEach(currencyCodes, id: \.self) { Text($0).tag($0) }
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                }

                if !matchingReminders.isEmpty { remindersSection }

                Section {
                    Button(showsDetails ? loc("Fewer Details") : loc("More Details"),
                           systemImage: showsDetails ? "chevron.up" : "chevron.down") { showsDetails.toggle() }
                        .buttonStyle(.borderless)
                }

                if showsDetails { detailSections }
            }
            .formStyle(.grouped)
            .navigationTitle(record == nil ? loc("New Service Record") : loc("Edit Service Record"))
            .navigationSubtitle(watch.displayName)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(record == nil ? loc("Add") : loc("Save")) { Task { await save() } }
                        .keyboardShortcut(.defaultAction)
                        .disabled(isSaving)
                }
            }
            .fileImporter(isPresented: $isAttaching, allowedContentTypes: [.pdf, .image], allowsMultipleSelection: true) { result in
                if case .success(let urls) = result { pendingFiles += urls.filter { !pendingFiles.contains($0) } }
                if case .failure(let error) = result { errorMessage = error.localizedDescription }
            }
            .alert("Couldn't Save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .alert("Some Files Weren't Attached", isPresented: Binding(get: { attachFailure != nil }, set: { if !$0 { attachFailure = nil; dismiss() } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("The service record was saved.\n\n\(attachFailure ?? "")")
            }
        }
        .frame(minWidth: 500, idealWidth: 540, minHeight: 380, idealHeight: showsDetails ? 660 : 480)
    }

    private var remindersSection: some View {
        Section {
            ForEach(matchingReminders, id: \.id) { task in
                Toggle("Mark “\(task.title)” as done", isOn: Binding(
                    get: { !skippedReminderIDs.contains(task.id) },
                    set: { if $0 { skippedReminderIDs.remove(task.id) } else { skippedReminderIDs.insert(task.id) } }
                ))
            }
        } header: {
            Text("Reminders")
        } footer: {
            Text("A repeating reminder is rescheduled from this service date.")
        }
    }

    @ViewBuilder
    private var detailSections: some View {
        Section("Work Performed") {
            Toggle("Movement serviced", isOn: $draft.movementServiced)
            Toggle("Timing adjusted", isOn: $draft.timingAdjusted)
            Toggle("Water resistance tested", isOn: $draft.waterResistanceTested)
            Toggle("Case polished", isOn: $draft.casePolished)
            Toggle("Bracelet polished", isOn: $draft.braceletPolished)
        }

        Section("Details") {
            TextField("Description", text: $draft.descriptionText, prompt: Text("Optional"), axis: .vertical).lineLimit(1...4)
            TextField("Parts Replaced", text: $draft.partsText, prompt: Text("One per line"), axis: .vertical).lineLimit(1...5)
            TextField("Notes", text: $draft.notes, prompt: Text("Optional"), axis: .vertical).lineLimit(1...5)
        }

        Section("Warranty") {
            Toggle("Warranty on this work", isOn: $draft.hasWarranty)
            if draft.hasWarranty {
                DatePicker("Expires", selection: $draft.warrantyExpiration, displayedComponents: .date)
                if record == nil {
                    Toggle("Remind me before it expires", isOn: $remindBeforeWarranty)
                }
            }
        }

        Section {
            ForEach(record?.documents ?? [], id: \.id) { document in
                Label(document.name, systemImage: document.type.systemImage).lineLimit(1)
            }
            ForEach(pendingFiles, id: \.self) { url in
                HStack {
                    Label(url.lastPathComponent, systemImage: "paperclip").lineLimit(1)
                    Spacer()
                    Button("Remove", systemImage: "minus.circle") { pendingFiles.removeAll { $0 == url } }
                        .labelStyle(.iconOnly).buttonStyle(.borderless)
                }
            }
            if !pendingFiles.isEmpty {
                Picker("Attach as", selection: $attachmentType) {
                    ForEach(DocumentType.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
            Button("Attach Files…", systemImage: "paperclip") { isAttaching = true }
        } header: {
            Text("Documents")
        } footer: {
            Text("Invoices or reports for this work. Files are copied into this app.")
        }
    }

    private var currencyCodes: [String] {
        let all = CurrencyPreference.allCodes
        return all.contains(draft.currency) ? all : [draft.currency] + all
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            let reminders = matchingReminders.filter { !skippedReminderIDs.contains($0.id) }
            let saved = try ServiceRecordEditor.save(draft, for: watch, existing: record, in: context)
            var failure: String?
            if !pendingFiles.isEmpty {
                failure = try DocumentService.importFiles(
                    pendingFiles, for: watch, type: attachmentType, date: draft.date, serviceRecord: saved,
                    storage: services.documents, context: context
                ).failureMessage
            }
            for task in reminders {
                try await ReminderService.complete(task, on: draft.date, in: context, scheduler: services.notifications)
            }
            if record == nil, draft.hasWarranty, remindBeforeWarranty {
                try await ReminderService.create(
                    kind: .warrantyExpiration, title: loc("Warranty expires"), dueDate: draft.warrantyExpiration, repeatMonths: nil,
                    for: watch, in: context, scheduler: services.notifications
                )
            }
            if let failure { attachFailure = failure } else { dismiss() }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct ServiceRecordHost: View {
    @Query private var matches: [Watch]

    init(watchID: UUID) {
        _matches = Query(filter: #Predicate<Watch> { $0.id == watchID })
    }

    var body: some View {
        if let watch = matches.first {
            ServiceRecordSheet(watch: watch)
        } else {
            ContentUnavailableView("Watch Not Found", systemImage: "clock.badge.questionmark").frame(minWidth: 360, minHeight: 240)
        }
    }
}
