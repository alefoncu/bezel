import SwiftData
import SwiftUI

/// Grouped results for the toolbar search field. Choosing a result goes straight to the object.
struct SearchResultsView: View {
    let router: AppRouter
    @Environment(\.openWindow) private var openWindow
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)])
    private var watches: [Watch]

    var body: some View {
        let results = GlobalSearch.results(in: watches, query: router.searchText)
        if results.isEmpty {
            ContentUnavailableView.search(text: router.searchText)
        } else {
            List {
                if !results.watches.isEmpty {
                    Section("Watches") {
                        ForEach(results.watches, id: \.id) { watch in
                            Button { open(watch) } label: {
                                result(watch.displayName, detail: detail(for: watch), symbol: "clock")
                            }
                        }
                    }
                }
                if !results.services.isEmpty {
                    Section("Service Records") {
                        ForEach(results.services) { hit in
                            Button { open(hit.watch) } label: {
                                result(
                                    hit.record.serviceProvider.isEmpty ? hit.record.serviceType.title : hit.record.serviceProvider,
                                    detail: "\(hit.record.serviceType.title) · \(hit.watch.displayName)",
                                    symbol: "wrench.and.screwdriver"
                                )
                            }
                        }
                    }
                }
                if !results.documents.isEmpty {
                    Section("Documents") {
                        ForEach(results.documents) { hit in
                            Button { open(hit.watch) } label: {
                                result(hit.document.name, detail: "\(hit.document.type.title) · \(hit.watch.displayName)", symbol: "doc.text")
                            }
                        }
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    private func result(_ title: String, detail: String, symbol: String) -> some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: symbol).foregroundStyle(.secondary).frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).lineLimit(1)
                Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }

    private func detail(for watch: Watch) -> String {
        var parts = [watch.reference, watch.ownershipStatus == .owned ? "" : watch.ownershipStatus.title]
        parts.removeAll { $0.isEmpty }
        return parts.joined(separator: " · ")
    }

    /// Owned, archived and dream watches are revealed in their section; sold records open their own window.
    private func open(_ watch: Watch) {
        switch watch.ownershipStatus {
        case .owned, .archived, .dream: router.reveal(watch)
        case .sold:
            openWindow(id: WindowID.watchDetail, value: watch.id)
        }
    }
}
