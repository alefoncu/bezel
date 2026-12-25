import AppKit
import SwiftData
import SwiftUI

/// Looks up the selected document for the inspector.
struct DocumentInspectorHost: View {
    @Query private var matches: [WatchDocument]
    private let hasSelection: Bool

    init(documentID: UUID?) {
        let id = documentID ?? UUID()
        _matches = Query(filter: #Predicate<WatchDocument> { $0.id == id })
        hasSelection = documentID != nil
    }

    var body: some View {
        if hasSelection, let document = matches.first {
            DocumentInspectorView(document: document)
        } else {
            ContentUnavailableView("No Selection", systemImage: "doc.text", description: Text("Select a document to see its details."))
        }
    }
}

struct DocumentInspectorView: View {
    let document: WatchDocument
    @Environment(\.services) private var services
    @Environment(\.openWindow) private var openWindow
    @State private var editing = false

    private var fileURL: URL? {
        guard let name = document.storedFileName, services.documents.fileExists(name) else { return nil }
        return services.documents.fileURL(for: name)
    }

    var body: some View {
        Form {
            Section {
                HStack {
                    Spacer()
                    DocumentThumbnail(url: fileURL, size: 160, fallbackSymbol: document.type.systemImage)
                    Spacer()
                }
                .listRowInsets(EdgeInsets())
                .padding(.vertical, Spacing.s)
                Text(document.name).font(.title3.weight(.semibold))
                if fileURL == nil {
                    Label("The stored file is missing", systemImage: "exclamationmark.triangle.fill")
                        .font(.callout).foregroundStyle(Theme.overdue)
                }
            }

            Section("Details") {
                LabeledContent("Type", value: document.type.title)
                LabeledContent("Date", value: document.date.formatted(date: .abbreviated, time: .omitted))
                if let watch = document.watch {
                    LabeledContent("Watch") {
                        Button(watch.displayName) { openWindow(id: WindowID.watchDetail, value: watch.id) }
                            .buttonStyle(.link)
                    }
                }
                if let size = document.storedFileName.flatMap({ services.documents.byteCount(of: $0) }) {
                    LabeledContent("Size", value: ByteCountFormatStyle().format(size))
                }
                if let original = document.originalFileName { LabeledContent("Original name", value: original) }
                if !document.notes.isEmpty { Text(document.notes).foregroundStyle(.secondary) }
            }

            Section {
                if let fileURL {
                    Button("Open", systemImage: "arrow.up.forward.app") { NSWorkspace.shared.open(fileURL) }
                    Button("Show in Finder", systemImage: "folder") { NSWorkspace.shared.activateFileViewerSelecting([fileURL]) }
                    ShareLink(item: fileURL) { Label("Share…", systemImage: "square.and.arrow.up") }
                }
                Button("Edit Details…", systemImage: "pencil") { editing = true }
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $editing) { DocumentEditSheet(document: document) }
    }
}
