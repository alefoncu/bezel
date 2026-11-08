import SwiftUI

/// A watch's own documents. They are the same records as on the global Documents screen.
struct WatchDocumentsTab: View {
    let watch: Watch
    @State private var selection: Set<UUID> = []
    @State private var isImporting = false

    private var documents: [WatchDocument] { watch.allDocuments }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            HStack {
                Text("Documents").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Import Document…", systemImage: "plus") { isImporting = true }
            }
            DocumentBrowser(
                documents: documents,
                watch: watch,
                selection: $selection,
                isImporting: $isImporting,
                embeddedHeight: CGFloat(min(max(documents.count, 4), 10)) * 36 + 44
            )
            Text("Select a document and press Space for Quick Look. Drag PDFs or images here to add them.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
