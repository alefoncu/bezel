import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct Chrono24ImportView: View {
    let onImport: (Watch) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services
    @State private var archive: Chrono24Archive?
    @State private var brand = ""
    @State private var model = ""
    @State private var reference = ""
    @State private var choosing = false
    @State private var loading = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("In Safari, open the individual watch in Watch Collection. Choose File → Save As, select Web Archive, then choose that file here.")
                        .foregroundStyle(.secondary)
                    Button("Choose Safari Web Archive…", systemImage: "doc") { choosing = true }
                        .disabled(loading)
                    if loading { ProgressView().controlSize(.small) }
                }
                if let archive {
                    Section("Watch") {
                        TextField("Brand", text: $brand)
                        TextField("Model", text: $model)
                        TextField("Reference", text: $reference)
                        LabeledContent("Import to", value: archive.isFollowed ? loc("Dream Collection") : loc("My Watches"))
                        if let amount = archive.amount, let currency = archive.currency {
                            LabeledContent("Estimated Market Value", value: MoneyFormatter(currencyCode: currency).string(from: amount))
                        } else {
                            Text("This archive has no supported market price. Save the page with prices in euros.")
                                .foregroundStyle(.secondary)
                        }
                        if archive.image == nil {
                            Text("The archive does not include the watch photo.")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Import from Chrono24")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import", action: save)
                        .keyboardShortcut(.defaultAction)
                        .disabled(loading || archive == nil || brand.trimmed.isEmpty || model.trimmed.isEmpty || reference.trimmed.isEmpty)
                }
            }
            .fileImporter(isPresented: $choosing, allowedContentTypes: [UTType(filenameExtension: "webarchive") ?? .data]) { result in
                do {
                    let file = try result.get()
                    archive = nil
                    loading = true
                    Task {
                        defer { loading = false }
                        do {
                            let parsed = try await Task.detached(priority: .userInitiated) { try Chrono24Archive.read(file) }.value
                            brand = parsed.suggestedBrand
                            model = parsed.suggestedModel
                            reference = parsed.reference
                            archive = parsed
                        } catch let failure {
                            error = failure.localizedDescription
                        }
                    }
                } catch let failure {
                    error = failure.localizedDescription
                }
            }
            .alert("Couldn't Import Watch", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(error ?? "")
            }
        }
        .frame(width: 560, height: 470)
    }

    private func save() {
        guard let archive else { return }
        do {
            let watch = try archive.importWatch(brand: brand, model: model, reference: reference,
                                                context: context, storage: services.imageStorage)
            dismiss()
            onImport(watch)
        } catch let failure {
            error = failure.localizedDescription
        }
    }
}
