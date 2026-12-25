import SwiftData
import SwiftUI

/// Chooses the watch, type and date for files being added. Names come from the file names.
struct DocumentImportSheet: View {
    let urls: [URL]
    /// When set (a watch's own tab) the watch isn't asked for.
    let fixedWatch: Watch?

    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services
    @Environment(\.dismiss) private var dismiss
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)]) private var watches: [Watch]

    @State private var watchID: UUID?
    /// `nil` guesses each file's type from its name (several files only).
    @State private var type: DocumentType?
    @State private var date = Date.now
    @State private var name: String
    @State private var notes = ""
    @State private var errorMessage: String?
    @State private var dismissAfterAlert = false

    init(urls: [URL], fixedWatch: Watch?, initialType: DocumentType? = nil) {
        self.urls = urls
        self.fixedWatch = fixedWatch
        let first = urls.first?.lastPathComponent ?? ""
        _type = State(initialValue: urls.count > 1 ? nil : initialType ?? DocumentService.guessType(fileName: first))
        _name = State(initialValue: DocumentService.baseName(of: first))
        _watchID = State(initialValue: fixedWatch?.id)
    }

    private var targetWatch: Watch? { fixedWatch ?? watches.first { $0.id == watchID } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if urls.count == 1 {
                        TextField("Name", text: $name)
                    } else {
                        LabeledContent("Files", value: plural(urls.count, "%lld document", "%lld documents"))
                    }
                    if fixedWatch == nil {
                        Picker("Watch", selection: $watchID) {
                            Text("Choose a Watch").tag(UUID?.none)
                            ForEach(watches, id: \.id) { Text($0.displayName).tag(Optional($0.id)) }
                        }
                    }
                    Picker("Type", selection: $type) {
                        if urls.count > 1 { Text("Automatic (by file name)").tag(DocumentType?.none) }
                        ForEach(DocumentType.allCases, id: \.self) { Label($0.title, systemImage: $0.systemImage).tag(Optional($0)) }
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Notes", text: $notes, axis: .vertical).lineLimit(1...4)
                } footer: {
                    Text("Files are copied into this app. Your originals aren't changed. Only PDFs and images are accepted.")
                }
                if urls.count > 1 {
                    Section("Files") {
                        ForEach(urls, id: \.self) { Text($0.lastPathComponent).lineLimit(1) }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Import Documents")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import", action: importFiles)
                        .keyboardShortcut(.defaultAction)
                        .disabled(targetWatch == nil)
                }
            }
            .alert("Import", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil; if dismissAfterAlert { dismiss() } } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .frame(minWidth: 460, idealWidth: 500, minHeight: 340)
    }

    private func importFiles() {
        guard let watch = targetWatch else { return }
        do {
            let result = try DocumentService.importFiles(
                urls, for: watch, type: type, date: date, name: name, notes: notes,
                storage: services.documents, context: context
            )
            if let message = result.failureMessage {
                // Whatever did import is kept; tell the user about the rest.
                dismissAfterAlert = result.importedCount > 0
                errorMessage = message
            } else {
                dismiss()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
