import SwiftData
import SwiftUI

/// Every document across the collection. A watch's own documents are also on its Documents tab.
struct DocumentsView: View {
    @Bindable var router: AppRouter
    @Query(sort: [SortDescriptor(\WatchDocument.date, order: .reverse)]) private var allDocuments: [WatchDocument]
    @State private var typeFilter: DocumentType?

    private var documents: [WatchDocument] {
        typeFilter.map { type in allDocuments.filter { $0.type == type } } ?? allDocuments
    }

    var body: some View {
        DocumentBrowser(
            documents: documents,
            selection: $router.selectedDocumentIDs,
            isImporting: $router.isImportingDocuments
        )
        .navigationSubtitle("\(documents.count) \(documents.count == 1 ? "document" : "documents")")
        .toolbar {
            ToolbarItem {
                Picker("Type", selection: $typeFilter) {
                    Text("All Types").tag(DocumentType?.none)
                    Divider()
                    ForEach(DocumentType.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
                }
                .pickerStyle(.menu)
                .help("Filter by document type")
            }
        }
    }
}
