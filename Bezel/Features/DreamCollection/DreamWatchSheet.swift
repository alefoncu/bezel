import SwiftData
import SwiftUI

/// Adds or edits a dream watch: what you want, what it's worth now, and the price you'd like to see.
struct DreamWatchSheet: View {
    let watch: Watch?

    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services
    @Environment(\.dismiss) private var dismiss
    @State private var draft: DreamWatchDraft
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(watch: Watch? = nil) {
        self.watch = watch
        _draft = State(initialValue: watch.map(DreamWatchDraft.init(watch:)) ?? DreamWatchDraft(currency: CurrencyPreference.stored))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Watch") {
                    if watch == nil {
                        CatalogWatchPicker(reference: draft.reference) { selected in
                            draft.brand = selected.brand
                            draft.model = selected.model
                            draft.reference = selected.reference
                        }
                    }
                    TextField("Brand", text: $draft.brand, prompt: Text("Required"))
                    TextField("Model", text: $draft.model, prompt: Text("Required"))
                    TextField("Reference", text: $draft.reference)
                    TextField("Year", value: $draft.productionYear, format: .number.grouping(.never))
                }

                Section {
                    Picker("Currency", selection: $draft.currency) {
                        ForEach(currencyCodes, id: \.self) { Text("\($0) — \(CurrencyPreference.name(for: $0))").tag($0) }
                    }
                    TextField("Estimated Market Value", value: $draft.estimatedValue, format: .number)
                    TextField("Target Price", value: $draft.targetPrice, format: .number)
                    Picker("Priority", selection: $draft.priority) {
                        ForEach(DreamPriority.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                } header: {
                    Text("Value and Target")
                } footer: {
                    Text("The estimate is what the watch is roughly worth now, from your own research. The target is the price you'd be glad to see it reach.")
                }

                Section {
                    Toggle("Alert when the value reaches my target", isOn: $draft.alertWhenBelowTarget)
                    Toggle("Alert on a material change", isOn: $draft.alertOnMaterialChange)
                    if draft.alertOnMaterialChange {
                        Stepper("Change of \(draft.materialChangePercent.formatted(.number.precision(.fractionLength(0...1))))% or more",
                                value: $draft.materialChangePercent, in: 1...50, step: 1)
                    }
                } header: {
                    Text("Alerts")
                } footer: {
                    Text("Alerts are checked when you save a manual valuation. Bezel updates the displayed asking price when market data is available.")
                }

                Section("Notes") {
                    TextField("Notes", text: $draft.notes, axis: .vertical).lineLimit(2...6).labelsHidden()
                }
            }
            .formStyle(.grouped)
            .navigationTitle(watch == nil ? loc("New Dream Watch") : loc("Edit Dream Watch"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(watch == nil ? loc("Add") : loc("Save")) { Task { await save() } }
                        .keyboardShortcut(.defaultAction)
                        .disabled(!draft.isValid || isSaving)
                }
            }
            .alert("Couldn't Save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .frame(minWidth: 500, idealWidth: 540, minHeight: 400, idealHeight: 640)
        .nativeDialogTouchBar("dreamWatch", confirmTitle: watch == nil ? loc("Add") : loc("Save"),
                              canConfirm: draft.isValid && !isSaving && errorMessage == nil,
                              cancel: { dismiss() }, confirm: { Task { await save() } })
    }

    private var currencyCodes: [String] {
        let all = CurrencyPreference.allCodes
        return all.contains(draft.currency) ? all : [draft.currency] + all
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            if draft.wantsAlerts { await PriceAlertService.ensureAuthorization(services.notifications) }
            if let watch {
                let previous = try DreamWatchEditor.update(watch, from: draft, in: context)
                await PriceAlertService.evaluate(watch, previous: previous, scheduler: services.notifications)
            } else {
                try DreamWatchEditor.create(draft, in: context)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// The right edit form for a watch: dream watches have no purchase details.
struct WatchEditContent: View {
    let watch: Watch
    @Environment(\.modelContext) private var context

    var body: some View {
        if watch.ownershipStatus == .dream {
            DreamWatchSheet(watch: watch)
        } else {
            WatchFormView(mode: .edit, draft: WatchDraft(watch: watch)) { draft in
                try WatchEditor.update(watch, from: draft, in: context)
            }
        }
    }
}
