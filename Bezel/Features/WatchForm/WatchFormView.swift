import SwiftData
import SwiftUI

/// Sheet for adding or editing a watch. Brand and model are the only required fields;
/// everything else is progressive disclosure.
struct WatchFormView: View {
    enum Mode { case add, edit }

    let mode: Mode
    @State private var draft: WatchDraft
    let onSave: (WatchDraft) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var showOwnership: Bool
    @State private var showSet: Bool
    @State private var showTechnical: Bool
    @State private var showOptional: Bool
    @State private var errorMessage: String?

    init(mode: Mode, draft: WatchDraft, onSave: @escaping (WatchDraft) throws -> Void) {
        self.mode = mode
        self.onSave = onSave
        _draft = State(initialValue: draft)
        let expand = mode == .edit
        _showOwnership = State(initialValue: expand)
        _showSet = State(initialValue: false)
        _showTechnical = State(initialValue: false)
        _showOptional = State(initialValue: expand)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Basic") {
                    if mode == .add {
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

                collapsible(loc("Ownership"), isExpanded: $showOwnership) {
                    Toggle("Purchase date", isOn: $draft.hasPurchaseDate)
                    if draft.hasPurchaseDate {
                        DatePicker("Date", selection: $draft.purchaseDate, in: ...Date.now, displayedComponents: .date)
                    }
                    Picker("Currency", selection: $draft.currency) {
                        ForEach(currencyCodes, id: \.self) { Text("\($0) — \(CurrencyPreference.name(for: $0))").tag($0) }
                    }
                    TextField("Purchase Price", value: $draft.purchasePrice, format: .number)
                    TextField("Purchased From", text: $draft.purchasedFrom)
                    TextField("Purchase Location", text: $draft.purchaseLocation)
                    enumPicker("Condition at Purchase", $draft.conditionAtPurchase)
                }

                collapsible(loc("Set"), isExpanded: $showSet) {
                    enumPicker("Box", $draft.boxStatus)
                    enumPicker("Papers", $draft.papersStatus)
                    enumPicker("Warranty Card", $draft.warrantyCardStatus)
                    enumPicker("Manuals", $draft.manualsStatus)
                    enumPicker("Hang Tags", $draft.hangTagsStatus)
                    enumPicker("Extra Links", $draft.extraLinksStatus)
                    TextField("Accessories", text: $draft.accessories)
                }

                collapsible(loc("Technical"), isExpanded: $showTechnical) {
                    enumPicker("Movement Type", $draft.movementType)
                    TextField("Movement", text: $draft.movementName, prompt: Text("e.g. Calibre 3235"))
                    TextField("Case Diameter (mm)", value: $draft.caseDiameter, format: .number.precision(.fractionLength(0...1)))
                    TextField("Case Material", text: $draft.caseMaterial)
                    TextField("Dial", text: $draft.dialDescription)
                    TextField("Bracelet or Strap", text: $draft.braceletOrStrap)
                    TextField("Water Resistance (m)", value: $draft.waterResistance, format: .number.grouping(.never))
                    TextField("Power Reserve (h)", value: $draft.powerReserve, format: .number.grouping(.never))
                }

                collapsible(loc("Optional"), isExpanded: $showOptional) {
                    TextField("Serial Number", text: $draft.serialNumber)
                    TextField("Nickname", text: $draft.nickname)
                    enumPicker("Condition", $draft.condition)
                    TextField("Estimated Market Value", value: $draft.currentEstimatedValue, format: .number)
                    TextField("Insurance Value", value: $draft.insuranceValue, format: .number)
                    TextField("Notes", text: $draft.notes, axis: .vertical)
                        .lineLimit(3...8)
                }
            }
            .formStyle(.grouped)
            .navigationTitle(mode == .add ? loc("New Watch") : loc("Edit Watch"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(mode == .add ? loc("Add") : loc("Save"), action: save)
                        .keyboardShortcut(.defaultAction)
                        .disabled(!draft.isValid)
                }
            }
            .alert("Couldn't Save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .frame(minWidth: 520, idealWidth: 560, minHeight: 360, idealHeight: 600)
        .nativeDialogTouchBar("watchForm", confirmTitle: mode == .add ? loc("Add") : loc("Save"),
                              canConfirm: draft.isValid && errorMessage == nil,
                              cancel: { dismiss() }, confirm: save)
    }

    /// A section whose fields are hidden until its header is clicked.
    private func collapsible<Content: View>(
        _ title: String,
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) -> some View {
        Section {
            Button {
                withAnimation(.snappy(duration: 0.2)) { isExpanded.wrappedValue.toggle() }
            } label: {
                HStack {
                    Text(title).fontWeight(.medium)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded.wrappedValue ? 90 : 0))
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(isExpanded.wrappedValue ? loc("Collapses section") : loc("Expands section"))

            if isExpanded.wrappedValue { content() }
        }
    }

    private var currencyCodes: [String] {
        let all = CurrencyPreference.allCodes
        return all.contains(draft.currency) ? all : ([draft.currency] + all)
    }

    private func enumPicker<T: Hashable & CaseIterable & TitledEnum>(_ title: String, _ binding: Binding<T>) -> some View
    where T.AllCases: RandomAccessCollection {
        Picker(title, selection: binding) {
            ForEach(Array(T.allCases), id: \.self) { Text($0.title).tag($0) }
        }
    }

    private func save() {
        do {
            try onSave(draft)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Presents the form for a new watch.
struct AddWatchSheet: View {
    @Environment(\.modelContext) private var context

    var body: some View {
        WatchFormView(mode: .add, draft: WatchDraft(currency: CurrencyPreference.stored)) { draft in
            try WatchEditor.create(from: draft, in: context)
        }
    }
}

/// Looks up the watch being edited and presents the form for it.
struct EditWatchSheet: View {
    @Environment(\.modelContext) private var context
    @Query private var matches: [Watch]

    init(watchID: UUID) {
        _matches = Query(filter: #Predicate<Watch> { $0.id == watchID })
    }

    var body: some View {
        if let watch = matches.first {
            WatchEditContent(watch: watch)
        } else {
            ContentUnavailableView("Watch Not Found", systemImage: "clock.badge.questionmark")
                .frame(minWidth: 360, minHeight: 240)
        }
    }
}
