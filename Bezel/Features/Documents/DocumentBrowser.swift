import AppKit
import QuickLook
import SwiftData
import SwiftUI

private struct ImportBatch: Identifiable {
    let id = UUID()
    let urls: [URL]
}

/// A table of documents with everything you can do to them: Quick Look (Space), open, reveal, share,
/// edit, delete, and import by file picker or drag and drop. Used by the Documents screen (all watches)
/// and by a watch's Documents tab.
struct DocumentBrowser: View {
    let documents: [WatchDocument]
    /// Set for a watch's own tab: imports go to this watch and the Watch column is hidden.
    var watch: Watch?
    @Binding var selection: Set<UUID>
    @Binding var isImporting: Bool
    /// Fixed height for use inside a scrolling page; `nil` fills the available space.
    var embeddedHeight: CGFloat?
    /// Set when a type filter is active: names what is being filtered and offers to remove it.
    var filteredType: DocumentType?
    var clearFilter: () -> Void = {}

    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services
    @State private var sortOrder = [KeyPathComparator(\DocumentRow.date, order: .reverse)]
    @State private var previewURL: URL?
    @State private var editing: WatchDocument?
    @State private var batch: ImportBatch?
    @State private var pendingDeletion: Set<UUID> = []
    @State private var errorMessage: String?
    /// In a small window the columns shrink and Size gives way, so nothing needs sideways scrolling.
    @State private var isNarrow = false

    private var rows: [DocumentRow] {
        documents.map { DocumentRow($0, storage: services.documents) }.sorted(using: sortOrder)
    }

    var body: some View {
        let rows = rows
        Group {
            if let embeddedHeight {
                table(rows).frame(height: embeddedHeight)
            } else {
                table(rows)
            }
        }
        .onGeometryChange(for: Bool.self) { $0.size.width < 700 } action: { isNarrow = $0 }
        .quickLookPreview($previewURL)
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.pdf, .image], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): if !urls.isEmpty { batch = ImportBatch(urls: urls) }
            case .failure(let error): errorMessage = error.localizedDescription
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard !urls.isEmpty else { return false }
            batch = ImportBatch(urls: urls)
            return true
        }
        .sheet(item: $batch) { DocumentImportSheet(urls: $0.urls, fixedWatch: watch) }
        .sheet(item: $editing) { DocumentEditSheet(document: $0) }
        .confirmationDialog(
            pendingDeletion.count == 1 ? loc("Delete this document?") : plural(pendingDeletion.count, "Delete %lld document?", "Delete %lld documents?"),
            isPresented: Binding(get: { !pendingDeletion.isEmpty }, set: { if !$0 { pendingDeletion = [] } }),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { deletePending() }
        } message: {
            Text("The stored file is deleted from this Mac too. Your original file isn't affected. This can't be undone.")
        }
        .alert("Documents", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: Table

    private func table(_ rows: [DocumentRow]) -> some View {
        Table(rows, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Name", value: \DocumentRow.name) { row in
                HStack(spacing: Spacing.s) {
                    DocumentThumbnail(url: url(for: row), size: 28, fallbackSymbol: row.document.type.systemImage)
                        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Theme.hairline))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(row.name).lineLimit(1)
                        if row.availability == .missing {
                            Label("File missing", systemImage: "exclamationmark.triangle.fill")
                                .font(.caption).foregroundStyle(Theme.overdue)
                        } else if let original = row.document.originalFileName, original != row.name {
                            Text(original).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
            }
            .width(min: 140, ideal: isNarrow ? 200 : 220)

            TableColumn("Type", value: \DocumentRow.typeTitle) { row in
                if isNarrow {
                    Image(systemName: row.document.type.systemImage).accessibilityLabel(row.typeTitle).help(row.typeTitle)
                } else {
                    Label(row.typeTitle, systemImage: row.document.type.systemImage).labelStyle(.titleAndIcon).lineLimit(1)
                }
            }
            .width(min: 40, ideal: isNarrow ? 44 : 130)

            TableColumn("Watch", value: \DocumentRow.watchName) { row in
                Text(row.watchName).lineLimit(1)
            }
            .width(min: 90, ideal: isNarrow ? 160 : 150)
            .defaultVisibility(watch == nil ? .automatic : .hidden)

            TableColumn("Date", value: \DocumentRow.date) { row in
                Text(row.date.formatted(date: .abbreviated, time: .omitted)).monospacedDigit()
            }
            .width(min: 80, ideal: isNarrow ? 90 : 110)

            if watch == nil && !isNarrow {
                TableColumn("Size", value: \DocumentRow.size) { row in
                    Text(row.size > 0 ? ByteCountFormatStyle().format(row.size) : "—").monospacedDigit().foregroundStyle(.secondary)
                }
                .width(min: 60, ideal: 80)
            }
        }
        // AppKit keeps the widths a table was built with, so build a new one when the size class flips.
        .id(isNarrow)
        .contextMenu(forSelectionType: UUID.self) { ids in
            contextMenu(for: ids)
        } primaryAction: { ids in
            quickLook(ids)
        }
        .onKeyPress(.space) {
            guard !selection.isEmpty else { return .ignored }
            quickLook(selection)
            return .handled
        }
        .alternatingRowBackgrounds(.disabled)
        .scrollContentBackground(.hidden)
        .overlay {
            if rows.isEmpty { emptyState }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if let filteredType {
            ContentUnavailableView {
                Label(locf("No documents of type “%@”", filteredType.title), systemImage: filteredType.systemImage)
            } actions: {
                Button("Show All Types", action: clearFilter).buttonStyle(.cabinet)
            }
        } else {
            noDocuments
        }
    }

    private var noDocuments: some View {
        ContentUnavailableView {
            Label("No Documents", systemImage: "doc.text")
        } description: {
            Text(watch == nil
                 ? loc("Keep invoices, warranty cards, service reports and certificates together. Drop PDFs or images here.")
                 : loc("No documents for this watch yet. Drop PDFs or images here."))
        } actions: {
            Button("Import Document…") { isImporting = true }
        }
    }

    @ViewBuilder
    private func contextMenu(for ids: Set<UUID>) -> some View {
        let selected = documents.filter { ids.contains($0.id) }
        if !selected.isEmpty {
            Button("Quick Look", systemImage: "eye") { quickLook(ids) }
            Button("Open", systemImage: "arrow.up.forward.app") { open(selected) }
            Button("Show in Finder", systemImage: "folder") { reveal(selected) }
            if selected.count == 1, let url = fileURL(of: selected[0]) {
                ShareLink(item: url) { Label("Share…", systemImage: "square.and.arrow.up") }
            }
            Divider()
            Button("Edit Details…", systemImage: "pencil") { editing = selected.first }
                .disabled(selected.count != 1)
            Button("Delete…", systemImage: "trash", role: .destructive) { pendingDeletion = ids }
        }
    }

    // MARK: Actions

    private func fileURL(of document: WatchDocument) -> URL? {
        guard let name = document.storedFileName, services.documents.fileExists(name) else { return nil }
        return services.documents.fileURL(for: name)
    }

    private func url(for row: DocumentRow) -> URL? { fileURL(of: row.document) }

    /// Quick Look the first selected document whose file is present; report the ones that aren't.
    private func quickLook(_ ids: Set<UUID>) {
        let selected = documents.filter { ids.contains($0.id) }
        guard let document = selected.first else { return }
        if let url = fileURL(of: document) {
            previewURL = url
        } else {
            errorMessage = DocumentStorageError.missing(document.name).localizedDescription
        }
    }

    private func open(_ selected: [WatchDocument]) {
        for document in selected {
            if let url = fileURL(of: document) {
                NSWorkspace.shared.open(url)
            } else {
                errorMessage = DocumentStorageError.missing(document.name).localizedDescription
            }
        }
    }

    private func reveal(_ selected: [WatchDocument]) {
        let urls = selected.compactMap(fileURL(of:))
        if urls.isEmpty {
            errorMessage = DocumentStorageError.missing(selected.first?.name ?? loc("Document")).localizedDescription
        } else {
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        }
    }

    private func deletePending() {
        let ids = pendingDeletion
        pendingDeletion = []
        selection.subtract(ids)
        for document in documents where ids.contains(document.id) {
            do { try DocumentService.delete(document, storage: services.documents, context: context) }
            catch { errorMessage = error.localizedDescription }
        }
    }
}
