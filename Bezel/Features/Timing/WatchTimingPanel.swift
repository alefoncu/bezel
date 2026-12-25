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
    @State private var selectedSessions: Set<UUID> = []
    @State private var showsMeasurements = false

    var body: some View {
        let summary = TimingDashboard.summary(for: watch)
        VStack(alignment: .leading, spacing: Spacing.xxl) {
            if summary.sessions.isEmpty {
                emptyState
            } else {
                header(summary)
                if summary.activeSession != nil { activeSessionRow(summary) }
                chartSection(summary)
                sessionsSection(summary)
                VStack(alignment: .leading, spacing: Spacing.m) {
                    ChapterHeading(loc("Position Analysis"))
                    PositionAnalysisView(rates: summary.positionRates, suggestion: summary.overnight)
                }
                DisclosureGroup(isExpanded: $showsMeasurements) {
                    measurementsSection.padding(.top, Spacing.m)
                } label: {
                    Text("Measurement History").font(.system(size: 13, weight: .semibold))
                }
                .cabinetCard()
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
            Text("Rate is how many seconds your watch gains or loses each day. Take two readings, hours or days apart, to find it.")
        } actions: {
            Button("Start Timing Session") { syncSheet = true }
                .buttonStyle(.cabinetPrimary)
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity, minHeight: 280)
    }

    // MARK: Header

    private func header(_ summary: WatchTimingSummary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Current Rate").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink2)
                        .accessibilityAddTraits(.isHeader)
                    if let current = summary.current {
                        Text(TimingRateFormatter.string(secondsPerDay: current.rate))
                            .font(.figure(64))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text("± \(current.uncertainty.formatted(.number.precision(.fractionLength(1)))) s/day · \(current.confidence.title.lowercased()) confidence")
                            .font(.system(size: 13)).foregroundStyle(Theme.ink2)
                        Text("Seconds your watch gains (+) or loses (−) each day.")
                            .font(.system(size: 11.5)).foregroundStyle(Theme.ink3)
                    } else {
                        Text("—").font(.figure(64))
                        Text("A rate needs at least two measurements.").font(.system(size: 13)).foregroundStyle(Theme.ink2)
                    }
                }
                Spacer()
                Button(summary.activeSession == nil ? loc("Start Timing Session") : loc("Add Measurement"),
                       systemImage: summary.activeSession == nil ? "gauge.with.needle" : "plus") { syncSheet = true }
                    .buttonStyle(.cabinetPrimary)
                    .controlSize(.large)
            }

            Hairline()
            HStack(alignment: .top, spacing: Spacing.l) {
                average(loc("30-Day Average"), summary.average30)
                average(loc("90-Day Average"), summary.average90)
                average(loc("1-Year Average"), summary.average365)
            }
            Hairline()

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

    private func average(_ title: String, _ rate: Double?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11.5)).foregroundStyle(Theme.ink3)
            Text(rate.map { TimingRateFormatter.string(secondsPerDay: $0) } ?? loc("No data"))
                .font(rate == nil ? .system(size: 13) : .figure(20))
                .foregroundStyle(rate == nil ? Theme.ink3 : Theme.ink)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Chart

    private func chartSection(_ summary: WatchTimingSummary) -> some View {
        let start = range.startDate(now: .now)
        let visible = summary.ratePoints.filter { start == nil || $0.date >= start! }
        return VStack(alignment: .leading, spacing: Spacing.m) {
            ChapterHeading(title: loc("Rate History")) {
                TimingRangePicker(range: $range)
            }
            RateHistoryChart(points: visible, allowsExpand: true)
        }
    }

    // MARK: Sessions

    private func activeSessionRow(_ summary: WatchTimingSummary) -> some View {
        let session = summary.activeSession
        return VStack(spacing: Spacing.m) {
            Hairline()
            HStack(spacing: Spacing.m) {
                Image(systemName: "record.circle").foregroundStyle(Theme.accent).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Session in progress").fontWeight(.medium)
                    Text("Started \(RelativeDateFormatter.string(from: session?.startDate ?? .now)) · \(plural(session?.allMeasurements.count ?? 0, "%lld measurement", "%lld measurements"))")
                        .font(.callout).foregroundStyle(Theme.ink2)
                }
                Spacer()
                Button("End Session") { end(session) }.buttonStyle(.cabinet)
                Button("Cancel…", role: .destructive) { confirmCancel = true }.buttonStyle(.cabinet)
            }
            Hairline()
        }
        .confirmationDialog("Cancel this session?", isPresented: $confirmCancel, titleVisibility: .visible) {
            Button("Cancel Session", role: .destructive) { cancel(session) }
        } message: {
            Text("Its measurements are kept, but they no longer count toward the watch's rate.")
        }
    }

    private func sessionsSection(_ summary: WatchTimingSummary) -> some View {
        let rows = summary.sessions.map(SessionRow.init).sorted(using: sessionSort)
        return VStack(alignment: .leading, spacing: Spacing.s) {
            ChapterHeading(title: loc("Sessions")) {
                Button("Show Session") { show(selectedSessions, in: summary) }
                    .buttonStyle(.cabinetLink)
                    .disabled(selectedSessions.count != 1)
            }
            Table(rows, selection: $selectedSessions, sortOrder: $sessionSort) {
                TableColumn("Started", value: \SessionRow.date) { row in
                    Text(row.date.formatted(date: .abbreviated, time: .shortened)).monospacedDigit()
                }
                .width(min: 130, ideal: 160)
                TableColumn("Status", value: \SessionRow.statusTitle)
                    .width(min: 70, ideal: 90)
                TableColumn("Measurements", value: \SessionRow.count) { row in Text("\(row.count)").monospacedDigit() }
                    .width(min: 50, ideal: 100)
                    .alignment(.numeric)
                TableColumn("Duration", value: \SessionRow.duration) { row in
                    Text(ElapsedFormatter.string(seconds: row.duration)).monospacedDigit()
                }
                .width(min: 50, ideal: 80)
                .alignment(.numeric)
                TableColumn("Rate", value: \SessionRow.rateSort) { row in
                    Text(row.rate.map { TimingRateFormatter.string(secondsPerDay: $0) } ?? "—").monospacedDigit()
                }
                .width(min: 70, ideal: 90)
                .alignment(.numeric)
                TableColumn("Confidence", value: \SessionRow.confidenceTitle)
                    .width(min: 60, ideal: 80)
                TableColumn("") { row in
                    Button("Show Session", systemImage: "chevron.right") { show([row.id], in: summary) }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                }
                .width(24)
            }
            .contextMenu(forSelectionType: UUID.self) { ids in
                Button("Show Session") { show(ids, in: summary) }.disabled(ids.count != 1)
            } primaryAction: { ids in
                show(ids, in: summary)
            }
            .alternatingRowBackgrounds(.disabled)
            .scrollContentBackground(.hidden)
            .frame(height: CGFloat(min(max(rows.count, 2), 8)) * 26 + 40)
            Text("Open a session to see its readings and delete a wrong one.")
                .font(.system(size: 11.5)).foregroundStyle(Theme.ink3)
        }
    }

    private func show(_ ids: Set<UUID>, in summary: WatchTimingSummary) {
        guard let id = ids.first else { return }
        detailSession = summary.sessions.first { $0.id == id }
    }

    // MARK: Measurements

    private var measurementsSection: some View {
        let rows = TimingDashboard.measurementRows(for: watch, limit: 200)
        return Table(rows) {
            TableColumn("Date") { row in Text(row.date.formatted(date: .abbreviated, time: .shortened)).monospacedDigit() }
                .width(min: 130, ideal: 160)
            TableColumn("Session") { row in Text(row.sessionStart.formatted(date: .abbreviated, time: .omitted)) }
                .width(min: 90, ideal: 110)
            TableColumn("Position") { row in Text(row.position == .unknown ? "—" : row.position.title) }
                .width(min: 70, ideal: 90)
            TableColumn("Elapsed") { row in Text(ElapsedFormatter.string(seconds: row.elapsed)).monospacedDigit() }
                .width(min: 50, ideal: 80)
                .alignment(.numeric)
            TableColumn("Offset") { row in
                Text(row.offset.formatted(.number.precision(.fractionLength(2)).sign(strategy: .always())) + " s").monospacedDigit()
            }
            .width(min: 60, ideal: 90)
            .alignment(.numeric)
            TableColumn("Rate") { row in
                Text(row.intervalRate.map { TimingRateFormatter.string(secondsPerDay: $0) } ?? "—").monospacedDigit()
            }
            .width(min: 70, ideal: 90)
            .alignment(.numeric)
        }
        .alternatingRowBackgrounds(.disabled)
        .scrollContentBackground(.hidden)
        .frame(height: CGFloat(min(max(rows.count, 2), 10)) * 26 + 40)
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
