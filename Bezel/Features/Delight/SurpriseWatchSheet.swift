import SwiftData
import SwiftUI

/// "Surprise Me": reveals a watch from the collection, favouring ones that have waited longest.
struct SurpriseWatchSheet: View {
    @Query private var watches: [Watch]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var chosen: Watch?
    @State private var seen: Set<UUID> = []
    @State private var errorMessage: String?
    @State private var worn = false

    var body: some View {
        VStack(spacing: Spacing.l) {
            if let chosen {
                card(for: chosen)
                    .id(chosen.id)
                    .transition(.asymmetric(insertion: .scale(scale: 0.92).combined(with: .opacity), removal: .opacity))
            } else {
                ContentUnavailableView("Nothing to Pick", systemImage: "dice",
                                       description: Text("Add a watch to your collection first."))
            }
            if let errorMessage { Text(errorMessage).foregroundStyle(.red).font(.caption) }
            HStack {
                Button("Close") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button("Another", systemImage: "dice") { next() }
                    .disabled(watches.filter { $0.ownershipStatus == .owned }.count < 2)
                Button(worn ? "Logged" : "Wear It Today", systemImage: worn ? "checkmark" : "checkmark.circle") { wear() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(chosen == nil || worn)
            }
        }
        .padding(Spacing.xl)
        .frame(width: 380)
        .bezelAnimation(.spring(duration: 0.45, bounce: 0.25), value: chosen?.id)
        .onAppear { if chosen == nil { next() } }
    }

    private func card(for watch: Watch) -> some View {
        VStack(spacing: Spacing.m) {
            WatchImageView(fileName: watch.primaryImageFileName, maxPixelSize: 700, identity: watch.marketIdentity)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 16))
            VStack(spacing: 2) {
                Text(watch.brand.uppercased()).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                Text(watch.model).font(.title2.weight(.semibold)).multilineTextAlignment(.center)
                Text(lastWornText(for: watch)).font(.callout).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func lastWornText(for watch: Watch) -> String {
        guard let last = watch.allWearLogs.map(\.date).max() else { return loc("Never worn yet.") }
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: last), to: .now).day ?? 0
        if days <= 0 { return loc("Already worn today.") }
        return String(format: loc("Last worn %lld days ago."), days)
    }

    private func next() {
        var generator = SystemRandomNumberGenerator()
        let previous = chosen?.id
        if let watch = SurprisePicker.pick(from: watches, excluding: seen, using: &generator)
            ?? SurprisePicker.pick(from: watches, excluding: previous.map { [$0] } ?? [], using: &generator) {
            chosen = watch
            seen.insert(watch.id)
            worn = WearService.isWorn(watch)
            Haptics.align()
        }
    }

    private func wear() {
        guard let chosen else { return }
        do {
            try WearService.wear(chosen, in: context)
            worn = true
            Haptics.tap()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
