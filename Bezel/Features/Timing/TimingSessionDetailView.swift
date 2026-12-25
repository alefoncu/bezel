import Charts
import SwiftData
import SwiftUI

/// One session in detail: its result, how sure we are, the readings and the fitted line.
struct TimingSessionDetailView: View {
    let session: TimingSession
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selection: Set<UUID> = []
    @State private var pendingDeletion: Set<UUID> = []
    @State private var isAdding = false
    @State private var confirmCancel = false
    @State private var errorMessage: String?

    var body: some View {
        let analysis = TimingEngine.analyze(TimingService.readings(of: session))
        let rows = TimingDashboard.rows(for: session)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    summary(analysis)
                    if rows.count >= 2 { OffsetChart(rows: rows, analysis: analysis) }
                    measurementTable(rows)
                    if !session.notes.isEmpty { Text(session.notes).foregroundStyle(.secondary) }
                }
                .padding(Spacing.xl)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("Timing Session")
            .navigationSubtitle(session.startDate.formatted(date: .abbreviated, time: .shortened))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                if session.status == .active {
                    ToolbarItem { Button("Add Measurement", systemImage: "plus") { isAdding = true } }
                    ToolbarItem {
                        Menu("Session", systemImage: "ellipsis.circle") {
                            Button("End Session") { endSession() }
                            Button("Cancel Session…", role: .destructive) { confirmCancel = true }
                        }
                    }
                }
            }
            .sheet(isPresented: $isAdding) {
                if let watch = session.watch { TimingSyncSheet(watch: watch) }
            }
            .confirmationDialog("Cancel this session?", isPresented: $confirmCancel, titleVisibility: .visible) {
                Button("Cancel Session", role: .destructive) { cancelSession() }
            } message: {
                Text("Its measurements are kept, but they no longer count toward the watch's rate.")
            }
            .confirmationDialog(
                pendingDeletion.count == 1 ? loc("Delete this measurement?") : locf("Delete %lld measurements?", pendingDeletion.count),
                isPresented: Binding(get: { !pendingDeletion.isEmpty }, set: { if !$0 { pendingDeletion = [] } }),
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) { deletePending() }
            } message: {
                Text("The session's rate is recalculated without it.")
            }
            .alert("Couldn't Update Session", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .background(Theme.canvas)
        .frame(minWidth: 680, idealWidth: 720, minHeight: 560, idealHeight: 680)
    }

    // MARK: Summary

    private func summary(_ analysis: SessionAnalysis?) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.m) {
                if let analysis {
                    Text(TimingRateFormatter.string(secondsPerDay: analysis.rate))
                        .font(.figure(46))
                    Text("± \(analysis.uncertainty.formatted(.number.precision(.fractionLength(1)))) s/day")
                        .foregroundStyle(Theme.ink2)
                } else {
                    Text("Not enough measurements yet")
                        .font(.title2.weight(.medium))
                }
                Spacer()
                Text(session.status.title)
                    .font(.callout)
                    .foregroundStyle(Theme.ink2)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), alignment: .topLeading)], alignment: .leading, spacing: Spacing.l) {
                MetricView(title: loc("Confidence"), value: session.confidenceLevel.title)
                MetricView(title: loc("Measurements"), value: "\(session.allMeasurements.count)",
                           detail: analysis.flatMap { $0.excludedCount > 0 ? plural($0.excludedCount, "%lld excluded as outlier", "%lld excluded as outliers") : nil })
                MetricView(title: loc("Duration"), value: analysis.map { ElapsedFormatter.string(seconds: $0.duration) } ?? "—")
                MetricView(title: loc("Consistency"),
                           value: analysis?.residualStdDev.map { "± \($0.formatted(.number.precision(.fractionLength(2)))) s" } ?? "—")
            }

            if let analysis {
                Text(explanation(for: analysis))
                    .font(.callout)
                    .foregroundStyle(analysis.confidence == .low ? Theme.soon : Theme.ink2)
            } else {
                Text("Take at least two measurements, hours or days apart, to calculate a rate.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private func explanation(for analysis: SessionAnalysis) -> String {
        switch analysis.confidence {
        case .low:
            loc("Low confidence: this session is short or has few measurements, so the rate could be off by several seconds a day. Measure again after a day or more.")
        case .medium:
            loc("Medium confidence. More measurements over a longer period would narrow the range.")
        case .high:
            loc("High confidence for a human-timed session. Pressing SYNC is accurate to about a quarter of a second.")
        }
    }

    // MARK: Measurements

    private func measurementTable(_ rows: [MeasurementRow]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            ChapterHeading(title: loc("Measurements")) {
                Button("Delete Measurement…") { pendingDeletion = selection }
                    .buttonStyle(.cabinetLink)
                    .disabled(selection.isEmpty)
            }
            Table(rows, selection: $selection) {
                TableColumn("Date") { row in
                    Text(row.date.formatted(date: .abbreviated, time: .standard)).monospacedDigit()
                }
                .width(min: 150, ideal: 180)
                TableColumn("Elapsed") { row in Text(ElapsedFormatter.string(seconds: row.elapsed)).monospacedDigit() }
                    .width(min: 60, ideal: 80)
                TableColumn("Position") { row in Text(row.position == .unknown ? "—" : row.position.title) }
                    .width(min: 70, ideal: 90)
                TableColumn("Offset") { row in
                    Text(row.offset.formatted(.number.precision(.fractionLength(2)).sign(strategy: .always())) + " s").monospacedDigit()
                }
                .width(min: 70, ideal: 90)
                TableColumn("Since Previous") { row in
                    Text(row.intervalRate.map { TimingRateFormatter.string(secondsPerDay: $0) } ?? "—").monospacedDigit()
                }
                .width(min: 90, ideal: 110)
                TableColumn("Note") { row in
                    Text(noteText(for: row)).foregroundStyle(row.isExcluded ? Theme.soon : Theme.ink2).lineLimit(1)
                }
            }
            .contextMenu(forSelectionType: UUID.self) { ids in
                Button("Delete Measurement…", systemImage: "trash", role: .destructive) { pendingDeletion = ids }
                    .disabled(ids.isEmpty)
            }
            .onDeleteCommand { pendingDeletion = selection }
            .alternatingRowBackgrounds(.disabled)
            .scrollContentBackground(.hidden)
            .frame(height: CGFloat(min(max(rows.count, 2), 9)) * 26 + 40)
        }
    }

    private func noteText(for row: MeasurementRow) -> String {
        [row.isExcluded ? loc("Outlier, not used") : nil, row.notes.nilIfBlank].compactMap { $0 }.joined(separator: " · ")
    }

    // MARK: Actions

    private func endSession() {
        do { try TimingService.endSession(session, in: context) } catch { errorMessage = error.localizedDescription }
    }

    private func cancelSession() {
        do { try TimingService.cancelSession(session, in: context); dismiss() } catch { errorMessage = error.localizedDescription }
    }

    private func deletePending() {
        let ids = pendingDeletion
        pendingDeletion = []
        selection.subtract(ids)
        for measurement in session.allMeasurements where ids.contains(measurement.id) {
            do { try TimingService.deleteMeasurement(measurement, in: context) } catch { errorMessage = error.localizedDescription }
        }
    }
}

/// Offset against elapsed time, with the fitted line whose slope is the rate.
private struct OffsetChart: View {
    let rows: [MeasurementRow]
    let analysis: SessionAnalysis?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            ChapterHeading(loc("Offset Over Time"))
            Chart {
                if let analysis, let first = rows.first {
                    let startHours = analysis.origin.timeIntervalSince(first.date) / 3600
                    let endHours = (rows.last?.elapsed ?? 0) / 3600
                    ForEach([startHours, endHours], id: \.self) { hours in
                        LineMark(x: .value("Hours", hours),
                                 y: .value("Fit", analysis.fit.intercept + analysis.fit.slope * (hours - startHours) * 3600),
                                 series: .value("Series", "Fit"))
                            .foregroundStyle(Theme.accent.opacity(0.6))
                    }
                }
                ForEach(rows) { row in
                    PointMark(x: .value("Hours", row.elapsed / 3600), y: .value("Offset", row.offset))
                        .symbol(row.isExcluded ? .cross : .circle)
                        .foregroundStyle(row.isExcluded ? Theme.soon : Theme.accent)
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .chartXAxisLabel("hours since first measurement")
            .chartYAxisLabel("offset (s)", position: .leading)
            .frame(height: 180)
            .accessibilityLabel("Offset over time chart")
        }
    }
}
