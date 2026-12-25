import SwiftUI

/// Chronological history assembled from the watch's records.
struct WatchHistoryTab: View {
    let watch: Watch
    @State private var kinds: Set<WatchEvent.Kind> = Set(WatchEvent.Kind.allCases).subtracting([.wear])

    var body: some View {
        let events = WatchTimeline.events(for: watch, kinds: kinds)
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack {
                Text("History").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Menu("Show", systemImage: "line.3.horizontal.decrease.circle") {
                    ForEach(WatchEvent.Kind.allCases) { kind in
                        Toggle(kind.title, isOn: Binding(
                            get: { kinds.contains(kind) },
                            set: { if $0 { kinds.insert(kind) } else { kinds.remove(kind) } }
                        ))
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
            if events.isEmpty {
                Text("No events match the current filter.").foregroundStyle(.secondary)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(events) { event in
                        EventRow(event: event)
                        Hairline()
                    }
                }
            }
        }
    }
}
