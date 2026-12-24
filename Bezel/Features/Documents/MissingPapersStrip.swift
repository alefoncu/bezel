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

    var body: some View {
        let gaps = DocumentGaps.gaps(in: watches)
        if !gaps.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Label(plural(gaps.count, "Papers missing for %lld watch", "Papers missing for %lld watches"),
                      systemImage: "exclamationmark.circle")
                    .font(.system(size: 13.5, weight: .semibold)).accessibilityAddTraits(.isHeader)
                ForEach(showsAll ? gaps : Array(gaps.prefix(3))) { gap in
                    HStack {
                        Text(gap.watch.displayName).fontWeight(.medium)
                        Text(gap.missing.map(\.title).joined(separator: ", ")).foregroundStyle(.secondary).lineLimit(1)
                        Spacer(minLength: Spacing.m)
                        Button("Add…") { target = gap; isImporting = true }
                            .accessibilityLabel("\(loc("Add")) \(gap.watch.displayName)")
                    }
                }
                if gaps.count > 3 {
                    Button(showsAll ? loc("Show Fewer") : loc("Show All")) { showsAll.toggle() }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.accent)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cabinetCard(padding: Spacing.l)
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
}
