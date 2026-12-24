import SwiftUI

/// Finds the exact catalogue variant from inside the add sheet: type, pick, and the form is filled.
struct CatalogWatchPicker: View {
    let select: (WatchIdentity) -> Void

    @Environment(\.services) private var services
    @State private var query = ""
    @State private var results: [WatchIdentity] = []
    @State private var status = ""
    @State private var isSearching = false

    var body: some View {
        if services.marketData.id == "dials" {
            TextField("Search the catalog", text: $query, prompt: Text("Reference or model"))
                .task(id: query.trimmed) { await search(query.trimmed) }
            if isSearching { ProgressView().controlSize(.small) }
            if !status.isEmpty { Text(status).foregroundStyle(.secondary) }
            ForEach(results.prefix(5), id: \.self) { watch in
                Button {
                    select(watch)
                    query = ""
                } label: {
                    HStack(spacing: Spacing.m) {
                        WatchImageView(fileName: nil, maxPixelSize: 112, identity: watch)
                            .frame(width: 36, height: 36).clipShape(.rect(cornerRadius: 6))
                        VStack(alignment: .leading) {
                            Text(watch.model)
                            Text("\(watch.brand) · \(watch.reference)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "plus.circle")
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            if results.count > 5 {
                Text("Keep typing to narrow the results.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func search(_ query: String) async {
        results = []
        status = ""
        guard query.count >= 2 else { isSearching = false; return }
        isSearching = true
        do {
            try await Task.sleep(for: .milliseconds(350))
            let choices = try await services.marketData.searchWatch(matching: query)
            try Task.checkCancellation()
            results = choices.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
            if results.isEmpty { status = loc("No catalog results. Try the reference number.") }
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            status = loc("The watch catalog is unavailable. Try again in a moment.")
        }
        isSearching = false
    }
}
