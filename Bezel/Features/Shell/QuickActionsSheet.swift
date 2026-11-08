import SwiftData
import SwiftUI

struct QuickAction: Identifiable {
    let id: String
    let title: String
    var subtitle: String?
    let systemImage: String
    /// Extra words that should match the search but aren't shown.
    var keywords = ""
    let perform: @MainActor () -> Void
}

/// What ⌘K offers. Only actions that apply to the current context are listed.
@MainActor
enum QuickActionCatalog {
    static func actions(router: AppRouter, watches: [Watch], openSettings: @escaping @MainActor @Sendable () -> Void) -> [QuickAction] {
        var result: [QuickAction] = []

        let commands: [AppAction] = [
            .addWatch, .addDreamWatch, .startTimingSession, .addMeasurement, .addServiceRecord, .addReminder,
            .recordValuation, .logWear, .logWearOnDate, .editWatch, .importDocument, .exportCollection,
            .showGalleryView, .showListView,
        ]
        for action in commands where router.canPerform(action) {
            result.append(QuickAction(id: "action-\(action.rawValue)", title: displayTitle(action), systemImage: action.systemImage,
                                      keywords: action == .addServiceRecord ? "log service" : "") { router.perform(action) })
        }

        for section in AppSection.allCases where section != router.section {
            result.append(QuickAction(id: "go-\(section.rawValue)", title: "Open \(section.title)", systemImage: section.systemImage) {
                router.section = section
            })
        }

        result.append(QuickAction(id: "settings", title: loc("Open Settings"), systemImage: "gearshape", keywords: "preferences", perform: openSettings))

        for watch in watches where watch.ownershipStatus != .sold {
            let status = watch.ownershipStatus == .owned ? "" : " · \(watch.ownershipStatus.title)"
            result.append(QuickAction(id: "watch-\(watch.id)", title: "Open \(watch.displayName)",
                                      subtitle: watch.reference.isEmpty ? status.trimmingCharacters(in: [" ", "·"]) : watch.reference + status,
                                      systemImage: "clock", keywords: [watch.serialNumber, watch.nickname].compactMap { $0 }.joined(separator: " ")) {
                router.reveal(watch)
            })
        }
        return result
    }

    private static func displayTitle(_ action: AppAction) -> String {
        action.title.replacingOccurrences(of: "…", with: "")
    }

    /// Every word typed must appear in the title, subtitle or keywords. Title matches rank first.
    static func filter(_ actions: [QuickAction], query: String, limit: Int = 40) -> [QuickAction] {
        let words = query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard !words.isEmpty else { return Array(actions.prefix(limit)) }

        func matches(_ action: QuickAction) -> Bool {
            let haystack = [action.title, action.subtitle ?? "", action.keywords].joined(separator: " ")
            return words.allSatisfy { haystack.localizedStandardContains($0) }
        }
        func rank(_ action: QuickAction) -> Int {
            if action.title.range(of: words[0], options: [.caseInsensitive, .diacriticInsensitive, .anchored]) != nil { return 0 }
            return words.allSatisfy { action.title.localizedStandardContains($0) } ? 1 : 2
        }
        return Array(actions.filter(matches).enumerated()
            .sorted { rank($0.element) != rank($1.element) ? rank($0.element) < rank($1.element) : $0.offset < $1.offset }
            .map(\.element).prefix(limit))
    }
}

/// ⌘K: type to run a command or jump to a watch. Up/Down choose, Return runs, Escape closes.
struct QuickActionsSheet: View {
    @Bindable var router: AppRouter
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openSettings) private var openSettings
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)]) private var watches: [Watch]
    @State private var query = ""
    @State private var selection: String?
    @FocusState private var fieldFocused: Bool

    var body: some View {
        let results = results()
        VStack(spacing: 0) {
            HStack(spacing: Spacing.s) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Type a command or a watch name", text: $query)
                    .textFieldStyle(.plain)
                    .font(.title3)
                    .focused($fieldFocused)
                    .accessibilityLabel("Quick Actions search")
                    .onKeyPress(.downArrow) { move(1, in: results); return .handled }
                    .onKeyPress(.upArrow) { move(-1, in: results); return .handled }
                    .onSubmit { run(results) }
            }
            .padding(Spacing.m)

            Divider()

            if results.isEmpty {
                ContentUnavailableView {
                    Label("No Matches", systemImage: "magnifyingglass")
                } actions: {
                    Button("Search Watches for “\(query)”") {
                        router.searchText = query
                        dismiss()
                    }
                    .disabled(query.trimmed.isEmpty)
                }
            } else {
                ScrollViewReader { proxy in
                    List(results, selection: $selection) { action in
                        HStack(spacing: Spacing.m) {
                            Image(systemName: action.systemImage).frame(width: 22).foregroundStyle(.secondary)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(action.title)
                                if let subtitle = action.subtitle, !subtitle.isEmpty {
                                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                        }
                        .tag(action.id)
                        .contentShape(.rect)
                        .onTapGesture { selection = action.id; run(results) }
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isButton)
                    }
                    .listStyle(.plain)
                    .onChange(of: selection) { _, id in if let id { proxy.scrollTo(id) } }
                }
            }
        }
        .frame(width: 560, height: 400)
        .onAppear { fieldFocused = true; selection = results.first?.id }
        .onChange(of: query) { selection = self.results().first?.id }
        .onExitCommand { dismiss() }
    }

    private func results() -> [QuickAction] {
        let all = QuickActionCatalog.actions(router: router, watches: watches) { openSettings() }
        return QuickActionCatalog.filter(all, query: query)
    }

    private func move(_ step: Int, in results: [QuickAction]) {
        guard !results.isEmpty else { return }
        let index = results.firstIndex { $0.id == selection } ?? (step > 0 ? -1 : results.count)
        selection = results[min(max(index + step, 0), results.count - 1)].id
    }

    private func run(_ results: [QuickAction]) {
        guard let action = results.first(where: { $0.id == selection }) ?? results.first else { return }
        dismiss()
        // Run after the sheet closes so actions that present their own sheet don't collide with it.
        Task { @MainActor in action.perform() }
    }
}
