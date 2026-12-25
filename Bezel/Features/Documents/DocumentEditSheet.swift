import SwiftData
import SwiftUI

/// Edits a document's details, moves it to another watch, or replaces its file.
struct DocumentEditSheet: View {
    let document: WatchDocument

    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services
    @Environment(\.dismiss) private var dismiss
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)]) private var watches: [Watch]

    @State private var name: String
    @State private var type: DocumentType
    @State private var date: Date
    @State private var notes: String
    @State private var watchID: UUID?
    @State private var isReplacing = false
    @State private var errorMessage: String?

    init(document: WatchDocument) {
        self.document = document
        _name = State(initialValue: document.name)
        _type = State(initialValue: document.type)
        _date = State(initialValue: document.date)
        _notes = State(initialValue: document.notes)
        _watchID = State(initialValue: document.watch?.id)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    Picker("Type", selection: $type) {
                        ForEach(DocumentType.allCases, id: \.self) { Label($0.title, systemImage: $0.systemImage).tag($0) }
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    Picker("Watch", selection: $watchID) {
                        ForEach(watches, id: \.id) { Text($0.displayName).tag(Optional($0.id)) }
                    }
                    TextField("Notes", text: $notes, axis: .vertical).lineLimit(1...5)
                }
                Section("File") {
                    LabeledContent("Original name", value: document.originalFileName ?? "—")
                    switch DocumentService.availability(of: document, storage: services.documents) {
                    case .available: Label("Stored on this Mac", systemImage: "checkmark.circle").foregroundStyle(.secondary)
                    case .missing: Label("The stored file is missing", systemImage: "exclamationmark.triangle.fill").foregroundStyle(Theme.overdue)
                    case .noFile: Label("No file attached", systemImage: "questionmark.circle").foregroundStyle(.secondary)
                    }
                    Button("Replace File…") { isReplacing = true }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Document Details")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).keyboardShortcut(.defaultAction)
                        .disabled(watchID == nil)
                }
            }
            .fileImporter(isPresented: $isReplacing, allowedContentTypes: [.pdf, .image]) { result in
                switch result {
                case .success(let url):
                    do { try DocumentService.replaceFile(of: document, with: url, storage: services.documents, context: context) }
                    catch { errorMessage = error.localizedDescription }
                case .failure(let error): errorMessage = error.localizedDescription
                }
            }
            .alert("Couldn't Save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .frame(minWidth: 460, idealWidth: 500, minHeight: 440)
    }

    private func save() {
        guard let watch = watches.first(where: { $0.id == watchID }) else { return }
        do {
            try DocumentService.update(document, name: name, type: type, date: date, notes: notes, watch: watch, in: context)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
