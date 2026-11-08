import SwiftData
import SwiftUI

/// A watch's wear at a glance, on its Overview tab: how often it's worn and how that compares.
struct WatchWearSection: View {
    let watch: Watch
    @Environment(\.modelContext) private var context
    @Query private var allWatches: [Watch]
    @State private var showingLog = false
    @State private var logToDelete: WearLog?
    @State private var errorMessage: String?

    private var recentLogs: [WearLog] {
        Array(watch.allWearLogs.sorted { $0.date > $1.date }.prefix(8))
    }

    var body: some View {
        let frequency = WearStatistics.recentFrequency(watch, window: 90)
        let overview = WearStatistics.overview(for: allWatches, period: .thisYear)
        let share = overview.summaries.first { $0.id == watch.id }?.share

        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack {
                Text("Wear").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                WearTodayButton(watch: watch)
                Button("Log Another Day…", systemImage: "calendar.badge.plus") { showingLog = true }
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), alignment: .topLeading)], alignment: .leading, spacing: Spacing.l) {
                MetricView(title: "Days Worn This Year", value: "\(WearStatistics.daysWornThisYear(watch))")
                MetricView(title: loc("Last Worn"), value: watch.lastWornDate.map { RelativeDateFormatter.string(from: $0) } ?? loc("Never logged"))
                MetricView(title: loc("Last 90 Days"), value: frequency.of > 0 ? "\(frequency.worn) of \(frequency.of) days" : "—")
                MetricView(title: loc("Share of Wear This Year"),
                           value: overview.totalDays > 0 ? (share ?? 0).formatted(.percent.precision(.fractionLength(0))) : "—")
            }

            if !recentLogs.isEmpty {
                VStack(spacing: 0) {
                    ForEach(recentLogs, id: \.id) { log in
                        HStack {
                            Text(log.date.formatted(date: .complete, time: .omitted))
                            if !log.notes.isEmpty { Text(log.notes).foregroundStyle(.secondary).lineLimit(1) }
                            Spacer()
                        }
                        .padding(.vertical, 6)
                        .contentShape(.rect)
                        .contextMenu {
                            Button("Remove This Day…", systemImage: "trash", role: .destructive) { logToDelete = log }
                        }
                        if log.id != recentLogs.last?.id { Divider() }
                    }
                }
            }
        }
        .sheet(isPresented: $showingLog) { WearLogSheet(watch: watch) }
        .confirmationDialog("Remove this wear day?", isPresented: Binding(get: { logToDelete != nil }, set: { if !$0 { logToDelete = nil } }), titleVisibility: .visible) {
            Button("Remove", role: .destructive) { removeLog() }
        }
        .alert("Couldn't Update Wear", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func removeLog() {
        guard let log = logToDelete else { return }
        logToDelete = nil
        do { try WearService.remove(log, in: context) } catch { errorMessage = error.localizedDescription }
    }
}
