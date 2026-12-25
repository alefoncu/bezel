import SwiftData
import SwiftUI

/// Every document across the collection. A watch's own documents are also on its Documents tab.
/// The archive comes first; what is missing sits below it, in a strip of limited height.
struct DocumentsView: View {
    @Bindable var router: AppRouter
    @Query(sort: [SortDescriptor(\WatchDocument.date, order: .reverse)]) private var allDocuments: [WatchDocument]
    @State private var typeFilter: DocumentType?

    private var documents: [WatchDocument] {
        typeFilter.map { type in allDocuments.filter { $0.type == type } } ?? allDocuments
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            ScreenHeader(title: loc("Documents"), eyebrow: plural(documents.count, "%lld document", "%lld documents"))
                .padding([.horizontal, .top], Theme.margin)
            DocumentBrowser(
                documents: documents,
                selection: $router.selectedDocumentIDs,
                isImporting: $router.isImportingDocuments,
                filteredType: typeFilter,
                clearFilter: { typeFilter = nil }
            )
            // The table insets its own rows; this lines its text up with the page margin.
            .padding(.horizontal, Theme.margin - 16)
            .frame(maxHeight: .infinity)
            MissingPapersStrip()
                .padding(.horizontal, Theme.margin)
        }
        .frame(maxWidth: 1100, alignment: .leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cabinetBackground()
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
            ToolbarItem {
                Button("Details", systemImage: "sidebar.trailing") { router.toggleInspector() }
                    .help("Show or hide document details")
            }
        }
    }
}
