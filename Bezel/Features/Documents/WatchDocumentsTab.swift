import SwiftUI

/// A watch's own documents. They are the same records as on the global Documents screen.
struct WatchDocumentsTab: View {
    let watch: Watch
    @State private var selection: Set<UUID> = []
    @State private var isImporting = false

    private var documents: [WatchDocument] { watch.allDocuments }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            ChapterHeading(title: loc("Documents")) {
                Button("Import Document…", systemImage: "plus") { isImporting = true }.buttonStyle(.cabinet)
            }
            DocumentBrowser(
                documents: documents,
                watch: watch,
                selection: $selection,
                isImporting: $isImporting,
                embeddedHeight: documents.isEmpty ? 200 : CGFloat(min(documents.count, 10)) * 40 + 36
            )
            Text("Select a document and press Space for Quick Look. Drag PDFs or images here to add them.")
                .font(.system(size: 11.5)).foregroundStyle(Theme.ink3)
        }
    }
}
