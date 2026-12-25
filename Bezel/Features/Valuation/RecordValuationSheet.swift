import SwiftData
import SwiftUI

/// Records a manual estimated market value. Appends to history; never edits earlier entries.
struct RecordValuationSheet: View {
    let watch: Watch
    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services
    @Environment(\.dismiss) private var dismiss
    @State private var value: Decimal?
    @State private var date = Date.now
    @State private var note = ""
    @State private var errorMessage: String?

    private var isValid: Bool { (value ?? 0) > 0 }
    private var money: MoneyFormatter { MoneyFormatter(currencyCode: watch.valuationCurrency) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if let current = watch.currentEstimatedValue {
                        LabeledContent("Current Estimate") {
                            Text(money.string(from: current)).monospacedDigit().sensitive()
                        }
                    }
                    AmountField(loc("Estimated Market Value"), value: $value, currency: watch.valuationCurrency)
                    if let current = watch.currentEstimatedValue, let value, value > 0, value != current {
                        LabeledContent("Difference") {
                            Text(money.signedString(from: value - current)).monospacedDigit().sensitive()
                        }
                    }
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                    TextField("Note", text: $note, prompt: Text("Optional, e.g. where the estimate came from"))
                } footer: {
                    Text("This is saved as an estimate in your valuation history. Earlier valuations are kept.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Record Valuation")
            .navigationSubtitle(watch.displayName)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .keyboardShortcut(.defaultAction)
                        .disabled(!isValid)
                }
            }
            .alert("Couldn't Save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .frame(minWidth: 440, idealWidth: 460, minHeight: 340)
    }

    private func save() {
        guard let value else { return }
        let previous = watch.currentEstimatedValue
        do {
            try MarketValueService.recordManual(value: value, date: date, note: note, for: watch, in: context)
            let scheduler = services.notifications
            Task { await PriceAlertService.evaluate(watch, previous: previous, scheduler: scheduler) }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Looks up the watch for a router-presented sheet.
struct RecordValuationHost: View {
    @Query private var matches: [Watch]

    init(watchID: UUID) {
        _matches = Query(filter: #Predicate<Watch> { $0.id == watchID })
    }

    var body: some View {
        if let watch = matches.first {
            RecordValuationSheet(watch: watch)
        } else {
            ContentUnavailableView("Watch Not Found", systemImage: "clock.badge.questionmark")
                .frame(minWidth: 360, minHeight: 240)
        }
    }
}
