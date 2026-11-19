import SwiftData
import SwiftUI

/// First screen. Answers: what is my collection worth, and does anything need attention?
/// The value-history chart and time filters arrive with market-value tracking (Phase 4).
struct OverviewView: View {
    @Bindable var router: AppRouter
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)])
    private var watches: [Watch]
    @AppStorage(SettingsKey.preferredCurrency) private var currency = CurrencyPreference.defaultCode
    @AppStorage(SettingsKey.overviewRange) private var range: HistoryRange = .oneYear
    @AppStorage(SettingsKey.hideValues) private var hideValues = false
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 44
    @State private var revision = 0
    @State private var summaryMemo = Memo<DataKey, PortfolioSummary>()
    @State private var attentionMemo = Memo<DataKey, [AttentionItem]>()
    @State private var historyMemo = Memo<DataKey, (items: [WatchValuation], excluded: Int)>()

    /// Identifies the data the aggregates were computed from.
    private struct DataKey: Equatable { var revision: Int; var count: Int; var currency: String; var day: Date }

    private var owned: [Watch] { watches.filter { $0.ownershipStatus == .owned } }

    var body: some View {
        if owned.isEmpty {
            NoWatchesView(router: router)
        } else {
            let key = DataKey(revision: revision, count: watches.count, currency: currency,
                              day: Calendar.current.startOfDay(for: .now))
            let summary = summaryMemo.get(key) { PortfolioCalculator.summary(for: watches, currency: currency) }
            let attention = attentionMemo.get(key) { AttentionService.items(for: watches) }
            let history = historyMemo.get(key) { PortfolioHistory.snapshots(from: watches, currency: currency) }
            let series = PortfolioHistory.series(history.items, range: range)
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xxl) {
                    header(summary, series: series)
                    chartSection(series, currency: summary.currency, excluded: history.excluded)
                    summaryGrid(summary)
                    CollectionSummaryCard(
                        facts: CollectionNarrator.facts(
                            summary: summary, attention: attention,
                            performance: series.performance.map { ($0.change, $0.fraction, range.description) },
                            hideValues: hideValues
                        ),
                        mode: .summary,
                        title: "Collection Summary"
                    )
                    if !attention.isEmpty { attentionSection(attention) }
                    collectionSection
                }
                .padding(Spacing.xl)
                .frame(maxWidth: .infinity, alignment: .leading)
                .tracksSavedData($revision)
                .background(alignment: .top) {
                    DialBackdrop(fileName: (owned.first(where: { WearService.isWorn($0) }) ?? owned.first)?.primaryImageFileName)
                        .frame(height: 340)
                }
            }
        }
    }

    // MARK: - Sections

    private func header(_ summary: PortfolioSummary, series: PortfolioSeries) -> some View {
        let money = MoneyFormatter(currencyCode: summary.currency)
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("My Collection")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .foregroundStyle(.secondary)
            Text(DailyGreeting.message(for: watches))
                .font(.callout)
                .foregroundStyle(.secondary)
            Text(money.string(from: summary.currentValue))
                .font(.system(size: heroSize, weight: .semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText())
                .bezelAnimation(.smooth, value: summary.currentValue)
                .sensitive()
            if let performance = series.performance {
                let change = Decimal(performance.change)
                Label {
                    HStack(spacing: Spacing.s) {
                        Text(money.signedString(from: change) + (performance.fraction.map { "  \(PercentageFormatter.signedString(fromFraction: $0))" } ?? ""))
                            .monospacedDigit()
                        Text(range.description).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: performance.change >= 0 ? "arrow.up.right" : "arrow.down.right")
                }
                .font(.title3)
                .foregroundStyle(performance.change >= 0 ? Color.green : Color.red)
                .sensitive()
                .accessibilityLabel("\(performance.change >= 0 ? "Gain" : "Loss") of \(money.string(from: Decimal(abs(performance.change)))), \(range.description)")
            }
            Text("Estimated market value")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func chartSection(_ series: PortfolioSeries, currency: String, excluded: Int) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            HStack {
                Spacer()
                RangePicker(range: $range)
            }
            ValueChart(
                points: ValueHistory.downsample(series.points, maxCount: 120),
                currencyCode: currency,
                height: 220,
                allowsExpand: true
            )
            .sensitive()
            ForEach(series.notes + (excluded > 0 ? ["\(excluded) \(excluded == 1 ? "watch uses" : "watches use") another currency and \(excluded == 1 ? "is" : "are") not in this chart."] : []), id: \.self) { note in
                Text(note).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func summaryGrid(_ summary: PortfolioSummary) -> some View {
        let money = MoneyFormatter(currencyCode: summary.currency)
        return VStack(alignment: .leading, spacing: Spacing.s) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), alignment: .topLeading)], alignment: .leading, spacing: Spacing.l) {
                MetricView(title: loc("Watches"), value: "\(summary.watchCount)")
                MetricView(title: loc("Invested Capital"), value: money.string(from: summary.investedCapital), isSensitive: true)
                MetricView(title: loc("Estimated Value"), value: money.string(from: summary.currentValue), isSensitive: true)
                MetricView(title: loc("Gain/Loss"), value: money.signedString(from: summary.gainLoss), isSensitive: true)
            }
            ForEach(notes(for: summary), id: \.self) { note in
                Text(note).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func notes(for summary: PortfolioSummary) -> [String] {
        var notes: [String] = []
        if summary.unvaluedCount > 0 {
            let n = summary.unvaluedCount
            notes.append("\(n) \(n == 1 ? "watch has" : "watches have") no estimated value. \(n == 1 ? "Its" : "Their") purchase price counts toward Invested Capital, but \(n == 1 ? "it is" : "they are") left out of value and gain/loss.")
        }
        if summary.otherCurrencyCount > 0 {
            notes.append("\(summary.otherCurrencyCount) \(summary.otherCurrencyCount == 1 ? "watch uses" : "watches use") another currency and \(summary.otherCurrencyCount == 1 ? "is" : "are") not included. Currency conversion isn't available yet.")
        }
        return notes
    }

    private func attentionSection(_ items: [AttentionItem]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Attention").font(.headline).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(items) { item in
                    Button {
                        if let watch = watches.first(where: { $0.id == item.watchID }) { router.reveal(watch) }
                    } label: {
                        HStack(spacing: Spacing.m) {
                            Image(systemName: symbol(for: item.kind))
                                .foregroundStyle(.orange)
                                .symbolEffect(.pulse, options: .repeat(2), isActive: item.kind == .serviceOverdue)
                                .frame(width: 20)
                            Text(item.message)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, Spacing.s)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    if item.id != items.last?.id { Divider() }
                }
            }
        }
    }

    private func symbol(for kind: AttentionItem.Kind) -> String {
        switch kind {
        case .serviceOverdue: "exclamationmark.triangle"
        case .serviceDue: "calendar.badge.clock"
        case .dreamTarget: "sparkles"
        case .timingChange: "gauge.with.needle"
        case .staleValuation: "clock.badge.exclamationmark"
        case .missingValuation: "questionmark.circle"
        case .noServiceHistory: "wrench.and.screwdriver"
        }
    }

    private var collectionSection: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack {
                Text("Watch Collection").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Show All") { router.section = .myWatches }
            }
            // Cards carry their own inset; pull the grid back so card edges align with the headings.
            WatchGalleryView(watches: owned, router: router)
                .padding(.horizontal, -Spacing.s)
        }
    }
}
