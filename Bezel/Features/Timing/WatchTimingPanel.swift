import SwiftData
import SwiftUI

/// Everything about one watch's timing. Used by the Timing screen and the watch window's Timing tab.
struct WatchTimingPanel: View {
    let watch: Watch
    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKey.timingRange) private var range: TimingRange = .all
    @State private var syncSheet = false
    @State private var detailSession: TimingSession?
    @State private var sessionSort = [KeyPathComparator(\SessionRow.date, order: .reverse)]
    @State private var errorMessage: String?
    @State private var confirmCancel = false
    @State private var showsAnalysis = false

    var body: some View {
        let summary = TimingDashboard.summary(for: watch)
        VStack(alignment: .leading, spacing: Spacing.xxl) {
            if summary.sessions.isEmpty {
                emptyState
            } else {
                header(summary)
                chartSection(summary)
                if summary.activeSession != nil { activeSessionCard(summary) }
                sessionsSection(summary)
                DisclosureGroup("Averages and Positions", isExpanded: $showsAnalysis) {
                    VStack(alignment: .leading, spacing: Spacing.xxl) {
                        averages(summary)
                        PositionAnalysisView(rates: summary.positionRates, suggestion: summary.overnight)
                    }
                    .font(.body)
                    .padding(.top, Spacing.m)
                }
                .font(.headline)
                measurementsSection
            }
        }
        .sheet(isPresented: $syncSheet) { TimingSyncSheet(watch: watch) }
        .sheet(item: $detailSession) { TimingSessionDetailView(session: $0) }
        .alert("Couldn't Update Session", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: Empty

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No Timing Data", systemImage: "gauge.with.needle")
        } description: {
            Text("No timing measurements yet. Start a timing session to see how this watch performs over time.")
        } actions: {
            Button("Start Timing Session") { syncSheet = true }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, minHeight: 280)
    }

    // MARK: Header

    private func header(_ summary: WatchTimingSummary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Current Rate").font(.headline).accessibilityAddTraits(.isHeader).foregroundStyle(.secondary)
                    if let current = summary.current {
                        Text(TimingRateFormatter.string(secondsPerDay: current.rate))
                            .font(.figure(46))
                        Text("± \(current.uncertainty.formatted(.number.precision(.fractionLength(1)))) s/day · \(current.confidence.title) confidence")
                            .font(.callout).foregroundStyle(.secondary)
                    } else {
                        Text("—").font(.system(size: 40, weight: .semibold))
                        Text("A rate needs at least two measurements.").font(.callout).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button(summary.activeSession == nil ? loc("Start Timing Session") : loc("Add Measurement"),
                       systemImage: summary.activeSession == nil ? "gauge.with.needle" : "plus") { syncSheet = true }
                    .buttonStyle(.cabinetPrimary)
                .controlSize(.large)
            }

            VStack(alignment: .leading, spacing: Spacing.s) {
                HealthBadge(status: summary.health.status)
                HealthReasonsView(assessment: summary.health)
            }

            if summary.trend.trend == .speedingUp || summary.trend.trend == .slowingDown,
               let baseline = summary.trend.baselineRate, let recent = summary.trend.recentRate {
                Label("Rate moved from about \(TimingRateFormatter.string(secondsPerDay: baseline)) to \(TimingRateFormatter.string(secondsPerDay: recent)) (previous year versus the last 90 days).",
                      systemImage: "chart.line.uptrend.xyaxis")
                    .font(.callout)
                    .foregroundStyle(Theme.soon)
            }
        }
    }

    // MARK: Chart

    private func chartSection(_ summary: WatchTimingSummary) -> some View {
        let start = range.startDate(now: .now)
        let visible = summary.ratePoints.filter { start == nil || $0.date >= start! }
        return VStack(alignment: .leading, spacing: Spacing.s) {
            HStack {
                Text("Rate History").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                TimingRangePicker(range: $range)
            }
            RateHistoryChart(points: visible, allowsExpand: true)
        }
    }

    private func averages(_ summary: WatchTimingSummary) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), alignment: .topLeading)], alignment: .leading, spacing: Spacing.l) {
            MetricView(title: loc("30-Day Average"), value: format(summary.average30))
            MetricView(title: loc("90-Day Average"), value: format(summary.average90))
            MetricView(title: loc("1-Year Average"), value: format(summary.average365))
        }
    }

    private func format(_ rate: Double?) -> String {
        rate.map { TimingRateFormatter.string(secondsPerDay: $0) } ?? loc("No data")
    }

    // MARK: Sessions

    private func activeSessionCard(_ summary: WatchTimingSummary) -> some View {
        let session = summary.activeSession
        return HStack(spacing: Spacing.m) {
            Image(systemName: "record.circle").foregroundStyle(.red).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("Session in progress").fontWeight(.medium)
                Text("Started \(RelativeDateFormatter.string(from: session?.startDate ?? .now)) · \(plural(session?.allMeasurements.count ?? 0, "%lld measurement", "%lld measurements"))")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Add Measurement") { syncSheet = true }
            Button("End Session") { end(session) }
            Button("Cancel…", role: .destructive) { confirmCancel = true }
        }
        .padding(Spacing.m)
        .background(Theme.surfaceRaised, in: .rect(cornerRadius: 12))
        .confirmationDialog("Cancel this session?", isPresented: $confirmCancel, titleVisibility: .visible) {
            Button("Cancel Session", role: .destructive) { cancel(session) }
        } message: {
            Text("Its measurements are kept, but they no longer count toward the watch's rate.")
        }
    }

    private func sessionsSection(_ summary: WatchTimingSummary) -> some View {
        let rows = summary.sessions.map(SessionRow.init).sorted(using: sessionSort)
        return VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Sessions").font(.headline).accessibilityAddTraits(.isHeader)
            Table(rows, sortOrder: $sessionSort) {
                TableColumn("Started", value: \SessionRow.date) { row in
                    Text(row.date.formatted(date: .abbreviated, time: .shortened)).monospacedDigit()
                }
                .width(min: 130, ideal: 160)
                TableColumn("Status", value: \SessionRow.statusTitle)
                    .width(min: 70, ideal: 90)
                TableColumn("Measurements", value: \SessionRow.count) { row in Text("\(row.count)").monospacedDigit() }
                    .width(min: 80, ideal: 100)
                TableColumn("Duration", value: \SessionRow.duration) { row in
                    Text(ElapsedFormatter.string(seconds: row.duration)).monospacedDigit()
                }
                .width(min: 70, ideal: 90)
                TableColumn("Rate", value: \SessionRow.rateSort) { row in
                    Text(row.rate.map { TimingRateFormatter.string(secondsPerDay: $0) } ?? "—").monospacedDigit()
                }
                .width(min: 80, ideal: 100)
                TableColumn("Confidence", value: \SessionRow.confidenceTitle)
                    .width(min: 70, ideal: 90)
            }
            .contextMenu(forSelectionType: UUID.self) { _ in } primaryAction: { ids in
                if let id = ids.first { detailSession = summary.sessions.first { $0.id == id } }
            }
            .frame(height: CGFloat(min(max(rows.count, 2), 8)) * 26 + 40)
            Text("Double-click a session for its measurements and chart.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Measurements

    private var measurementsSection: some View {
        let rows = TimingDashboard.measurementRows(for: watch, limit: 200)
        return VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Measurement History").font(.headline).accessibilityAddTraits(.isHeader)
            Table(rows) {
                TableColumn("Date") { row in Text(row.date.formatted(date: .abbreviated, time: .shortened)).monospacedDigit() }
                    .width(min: 130, ideal: 160)
                TableColumn("Session") { row in Text(row.sessionStart.formatted(date: .abbreviated, time: .omitted)) }
                    .width(min: 90, ideal: 110)
                TableColumn("Position") { row in Text(row.position == .unknown ? "—" : row.position.title) }
                    .width(min: 70, ideal: 90)
                TableColumn("Elapsed") { row in Text(ElapsedFormatter.string(seconds: row.elapsed)).monospacedDigit() }
                    .width(min: 60, ideal: 80)
                TableColumn("Offset") { row in
                    Text(row.offset.formatted(.number.precision(.fractionLength(2)).sign(strategy: .always())) + " s").monospacedDigit()
                }
                .width(min: 70, ideal: 90)
                TableColumn("Rate") { row in
                    Text(row.intervalRate.map { TimingRateFormatter.string(secondsPerDay: $0) } ?? "—").monospacedDigit()
                }
                .width(min: 80, ideal: 100)
            }
            .frame(height: CGFloat(min(max(rows.count, 2), 10)) * 26 + 40)
        }
    }

    // MARK: Actions

    private func end(_ session: TimingSession?) {
        guard let session else { return }
        do { try TimingService.endSession(session, in: context) } catch { errorMessage = error.localizedDescription }
    }

    private func cancel(_ session: TimingSession?) {
        guard let session else { return }
        do { try TimingService.cancelSession(session, in: context) } catch { errorMessage = error.localizedDescription }
    }
}

/// Flat, sortable snapshot of a session for the table.
private struct SessionRow: Identifiable, Hashable {
    let id: UUID
    let date: Date
    let statusTitle: String
    let count: Int
    let duration: TimeInterval
    let rate: Double?
    let rateSort: Double
    let confidenceTitle: String

    @MainActor
    init(_ session: TimingSession) {
        id = session.id
        date = session.startDate
        statusTitle = session.status.title
        count = session.allMeasurements.count
        let times = session.allMeasurements.map(\.referenceTimestamp)
        duration = (times.max() ?? .now).timeIntervalSince(times.min() ?? .now)
        rate = session.calculatedRateSecondsPerDay
        rateSort = session.calculatedRateSecondsPerDay ?? -.infinity
        confidenceTitle = session.calculatedRateSecondsPerDay == nil ? "—" : session.confidenceLevel.title
    }
}
