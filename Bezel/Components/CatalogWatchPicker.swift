import SwiftUI

/// Finds the exact catalogue variant from inside the add sheet: type, pick, and the form is filled.
struct CatalogWatchPicker: View {
    let select: (WatchIdentity) -> Void

    @Environment(\.services) private var services
    @State private var query = ""
    @State private var results: [WatchIdentity] = []
    @State private var status = ""
    @State private var isSearching = false
    @State private var highlighted = 0
    @State private var picked: WatchIdentity?

    var body: some View {
        if services.marketData.id == "dials" {
            TextField("Search the catalog", text: $query, prompt: Text("Reference or model"))
                .task(id: query.trimmed) { await search(query.trimmed) }
                .onKeyPress(.downArrow) { move(1) }
                .onKeyPress(.upArrow) { move(-1) }
                .onKeyPress(.return) {
                    guard results.indices.contains(highlighted) else { return .ignored }
                    pick(results[highlighted])
                    return .handled
                }
            if isSearching { ProgressView().controlSize(.small) }
            if !status.isEmpty { Text(status).foregroundStyle(Theme.ink2) }
            ForEach(Array(results.prefix(5).enumerated()), id: \.element) { index, watch in
                Button { pick(watch) } label: {
                    row(watch, symbol: "plus.circle", height: 45)
                        .background(index == highlighted ? Theme.accentWash : .clear, in: .rect(cornerRadius: Theme.plateRadius))
                }
                .buttonStyle(.plain)
            }
            // What was chosen, pictured: "is this the one?"
            if results.isEmpty, query.isEmpty, let picked {
                row(picked, symbol: "checkmark", height: 100)
                    .accessibilityElement(children: .combine)
            }
            if results.count > 5 {
                Text("Keep typing to narrow the results.").font(.caption).foregroundStyle(Theme.ink2)
            }
        }
    }

    private func row(_ watch: WatchIdentity, symbol: String, height: CGFloat) -> some View {
        HStack(spacing: Spacing.m) {
            WatchImageView(fileName: nil, maxPixelSize: Int(height * 3), identity: watch)
                .frame(width: height * 0.8, height: height)
                .clipShape(.rect(cornerRadius: 4))
            VStack(alignment: .leading) {
                Text(watch.model).font(.display(14))
                Text("\(watch.brand) · \(watch.reference)").font(.caption).foregroundStyle(Theme.ink2)
            }
            Spacer()
            Image(systemName: symbol).foregroundStyle(Theme.accent)
        }
        .contentShape(.rect)
    }

    private func pick(_ watch: WatchIdentity) {
        picked = watch
        select(watch)
        query = ""
    }

    private func move(_ step: Int) -> KeyPress.Result {
        let count = min(results.count, 5)
        guard count > 0 else { return .ignored }
        highlighted = min(max(highlighted + step, 0), count - 1)
        return .handled
    }

    private func search(_ query: String) async {
        results = []
        status = ""
        highlighted = 0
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
