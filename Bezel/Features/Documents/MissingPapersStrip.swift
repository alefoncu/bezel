import SwiftData
import SwiftUI

/// What is missing, first: one line per watch with a button that imports straight into it.
struct MissingPapersStrip: View {
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)]) private var watches: [Watch]
    @State private var showsAll = false
    @State private var target: DocumentGaps.Gap?
    @State private var isImporting = false
    @State private var batch: Batch?
    @State private var errorMessage: String?

    private struct Batch: Identifiable {
        let id = UUID()
        let urls: [URL]
        let watch: Watch
        let type: DocumentType?
    }

    private let rowHeight: CGFloat = 44

    var body: some View {
        let gaps = DocumentGaps.gaps(in: watches)
        if !gaps.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ChapterHeading(title: plural(gaps.count, "Papers missing for %lld watch", "Papers missing for %lld watches")) {
                    if gaps.count > 2 {
                        Button(showsAll ? loc("Show Fewer") : loc("Show All")) { showsAll.toggle() }
                            .buttonStyle(.cabinetLink)
                    }
                }
                // Never taller than a few rows, however many watches there are: the archive stays in view.
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(gaps) { gap in row(gap) }
                    }
                }
                .frame(height: min(CGFloat(gaps.count), showsAll ? 5 : 2) * rowHeight)
            }
            .padding(.bottom, Spacing.m)
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.pdf, .image], allowsMultipleSelection: true) { result in
                switch result {
                case .success(let urls):
                    // With one file we know what it is; with several, each name says.
                    guard let target, !urls.isEmpty else { return }
                    batch = Batch(urls: urls, watch: target.watch, type: urls.count == 1 ? target.missing.first : nil)
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
            .sheet(item: $batch) { DocumentImportSheet(urls: $0.urls, fixedWatch: $0.watch, initialType: $0.type) }
            .alert("Import", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func row(_ gap: DocumentGaps.Gap) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: Spacing.m) {
                WatchThumbnail(watch: gap.watch, size: 32)
                Text(gap.watch.displayName).font(.display(14)).lineLimit(1)
                Text(gap.missing.map(\.title).joined(separator: ", ")).font(.system(size: 12)).foregroundStyle(Theme.ink2).lineLimit(1)
                Spacer(minLength: Spacing.m)
                Button("Add…") { target = gap; isImporting = true }
                    .buttonStyle(.cabinet)
                    .controlSize(.small)
                    .accessibilityLabel("\(loc("Add")) \(gap.watch.displayName)")
            }
            .frame(height: rowHeight - 1)
            Hairline()
        }
    }
}
