import AppKit
import SwiftData
import SwiftUI

/// Grouped results for the toolbar search field. The arrows move through them and Return opens the
/// selected one, also while the cursor is still in the search field.
struct SearchResultsView: View {
    let router: AppRouter
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)])
    private var watches: [Watch]
    @State private var selected = 0
    @State private var keys = SearchKeyMonitor()

    private struct Hit: Identifiable {
        enum Target { case watch(Watch), service(Watch), document(UUID) }
        let id: String
        let watch: Watch
        let title: String
        let detail: String
        let target: Target
    }

    private struct Group: Identifiable {
        let title: String
        let hits: [Hit]
        var id: String { title }
    }

    private var groups: [Group] {
        let results = GlobalSearch.results(in: watches, query: router.searchText)
        return [
            Group(title: loc("Watches"), hits: results.watches.filter { $0.ownershipStatus != .dream }.map(watchHit)),
            Group(title: loc("Wanted"), hits: results.watches.filter { $0.ownershipStatus == .dream }.map(watchHit)),
            Group(title: loc("Service Records"), hits: results.services.map { hit in
                Hit(id: "s-\(hit.record.id)", watch: hit.watch,
                    title: hit.record.serviceProvider.isEmpty ? hit.record.serviceType.title : hit.record.serviceProvider,
                    detail: "\(hit.record.serviceType.title) · \(hit.watch.displayName) · \(hit.record.date.formatted(date: .abbreviated, time: .omitted))",
                    target: .service(hit.watch))
            }),
            Group(title: loc("Documents"), hits: results.documents.map { hit in
                Hit(id: "d-\(hit.document.id)", watch: hit.watch, title: hit.document.name,
                    detail: "\(hit.document.type.title) · \(hit.watch.displayName)", target: .document(hit.document.id))
            }),
        ].filter { !$0.hits.isEmpty }
    }

    private func watchHit(_ watch: Watch) -> Hit {
        let status = watch.ownershipStatus == .owned || watch.ownershipStatus == .dream ? "" : watch.ownershipStatus.title
        return Hit(id: "w-\(watch.id)", watch: watch, title: watch.displayName,
                   detail: [watch.reference, status].filter { !$0.isEmpty }.joined(separator: " · "), target: .watch(watch))
    }

    var body: some View {
        let groups = groups
        let flat = groups.flatMap(\.hits)
        let current = flat.indices.contains(selected) ? flat[selected].id : flat.first?.id
        SwiftUI.Group {
            if flat.isEmpty {
                ContentUnavailableView.search(text: router.searchText)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: Spacing.xxl) {
                            ScreenHeader(title: loc("Search"), eyebrow: plural(flat.count, "%lld result", "%lld results"))
                            ForEach(groups) { group in
                                VStack(alignment: .leading, spacing: 0) {
                                    ChapterHeading(group.title).padding(.bottom, Spacing.s)
                                    ForEach(group.hits) { hit in
                                        row(hit, isSelected: hit.id == current).id(hit.id)
                                        Hairline()
                                    }
                                }
                            }
                        }
                        .padding(Theme.margin)
                        .frame(maxWidth: 1100, alignment: .leading)
                        .frame(maxWidth: .infinity)
                    }
                    .onChange(of: selected) { if let current { proxy.scrollTo(current) } }
                }
            }
        }
        .cabinetBackground()
        .background(WindowReader { keys.window = $0 })
        .onChange(of: router.searchText) { selected = 0 }
        .onAppear {
            keys.start { key in
                let flat = self.groups.flatMap(\.hits)
                guard !flat.isEmpty else { return false }
                switch key {
                case .up: selected = max(min(selected, flat.count - 1) - 1, 0)
                case .down: selected = min(selected + 1, flat.count - 1)
                case .open: open(flat[min(selected, flat.count - 1)])
                }
                return true
            }
        }
        .onDisappear { keys.stop() }
    }

    private func row(_ hit: Hit, isSelected: Bool) -> some View {
        Button { open(hit) } label: {
            HStack(spacing: Spacing.l) {
                WatchThumbnail(watch: hit.watch, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(hit.title).font(.display(16)).lineLimit(1)
                    if !hit.detail.isEmpty {
                        Text(hit.detail).font(.system(size: 12)).foregroundStyle(Theme.ink2).lineLimit(1)
                    }
                }
                Spacer(minLength: Spacing.m)
                if case .watch(let watch) = hit.target, let value = watch.currentEstimatedValue {
                    Text(MoneyFormatter(currencyCode: watch.valuationCurrency).string(from: value))
                        .font(.figure(17)).sensitive()
                }
            }
            .padding(.vertical, Spacing.s)
            .padding(.horizontal, Spacing.s)
            .background(isSelected ? Theme.accentWash : .clear, in: .rect(cornerRadius: Theme.plateRadius))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func open(_ hit: Hit) {
        switch hit.target {
        case .watch(let watch), .service(let watch):
            router.reveal(watch)
        case .document(let id):
            router.go(to: .documents)
            router.selectedDocumentIDs = [id]
        }
    }
}

/// Arrow keys and Return for the results while the focus stays in the toolbar's search field, which
/// SwiftUI gives this view no way to observe.
@MainActor
private final class SearchKeyMonitor {
    enum Key { case up, down, open }

    weak var window: NSWindow?
    private var monitor: Any?

    func start(_ handle: @escaping @MainActor (Key) -> Bool) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let code = event.keyCode
            let modified = !event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty
            let windowID = event.window.map(ObjectIdentifier.init)
            let handled = MainActor.assumeIsolated { () -> Bool in
                guard let window = self?.window, windowID == ObjectIdentifier(window), !modified else { return false }
                // Text being composed keeps its keys.
                if let editor = window.firstResponder as? NSTextView, editor.hasMarkedText() { return false }
                switch code {
                case 125: return handle(.down)
                case 126: return handle(.up)
                case 36, 76: return handle(.open)
                default: return false
                }
            }
            return handled ? nil : event
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

private struct WindowReader: NSViewRepresentable {
    let found: (NSWindow?) -> Void

    final class Probe: NSView {
        var found: ((NSWindow?) -> Void)?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            found?(window)
        }
    }

    func makeNSView(context: Context) -> Probe {
        let view = Probe()
        view.found = found
        return view
    }

    func updateNSView(_ view: Probe, context: Context) {}
}
