import SwiftUI

/// Selects the exact catalogue variant before Bezel starts tracking it.
struct CatalogWatchPicker: View {
    var reference: String
    let select: (WatchIdentity) -> Void

    @Environment(\.services) private var services
    @State private var showing = false

    var body: some View {
        if services.marketData.id == "dials" {
            Button("Find in Watch Catalog…", systemImage: "magnifyingglass") { showing = true }
                .sheet(isPresented: $showing) {
                    CatalogWatchSearch(query: reference, select: select)
                }
        }
    }
}

private struct CatalogWatchSearch: View {
    let select: (WatchIdentity) -> Void
    @Environment(\.services) private var services
    @Environment(\.dismiss) private var dismiss
    @State private var query: String
    @State private var results: [WatchIdentity] = []
    @State private var status = ""
    @State private var isSearching = false

    init(query: String, select: @escaping (WatchIdentity) -> Void) {
        _query = State(initialValue: query)
        self.select = select
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text("Find in Watch Catalog").font(.title2.bold())
            TextField("Reference or model", text: $query)
                .textFieldStyle(.roundedBorder)
            if isSearching { ProgressView().controlSize(.small) }
            if !status.isEmpty { Text(status).foregroundStyle(.secondary) }
            List(results, id: \.self) { watch in
                Button {
                    select(watch)
                    dismiss()
                } label: {
                    HStack(spacing: Spacing.m) {
                        WatchImageView(fileName: nil, maxPixelSize: 112, identity: watch)
                            .frame(width: 44, height: 44).clipShape(.rect(cornerRadius: 6))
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
            Text("Bezel gets the catalog photo and current asking prices from Dials when available.")
                .font(.callout).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(Spacing.l)
        .frame(width: 560, height: 460)
        .task(id: query.trimmed) { await search(query.trimmed) }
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
