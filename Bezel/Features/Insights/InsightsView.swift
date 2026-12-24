import SwiftData
import SwiftUI

/// Collection analytics. Each section answers a question a collector asks; a figure appears only
/// when the data behind it exists.
struct InsightsView: View {
    @Bindable var router: AppRouter
    @Environment(\.openWindow) private var openWindow
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)]) private var watches: [Watch]
    @AppStorage(SettingsKey.preferredCurrency) private var currency = CurrencyPreference.defaultCode
    @AppStorage(SettingsKey.insightsPeriod) private var period: InsightsPeriod = .thisYear

    @State private var revision = 0
    @State private var insightsMemo = Memo<DataKey, CollectionInsights>()
    @State private var wearMemo = Memo<WearKey, WearOverview>()

    private struct DataKey: Equatable { var revision: Int; var count: Int; var currency: String }
    private struct WearKey: Equatable { var data: DataKey; var period: InsightsPeriod; var day: Date }

    private var owned: [Watch] { watches.filter { $0.ownershipStatus == .owned } }

    var body: some View {
        if owned.isEmpty {
            NoWatchesView(router: router)
        } else {
            let key = DataKey(revision: revision, count: watches.count, currency: currency)
            let insights = insightsMemo.get(key) { CollectionInsightsCalculator.compute(for: watches, currency: currency) }
            let wear = wearMemo.get(WearKey(data: key, period: period, day: Calendar.current.startOfDay(for: .now))) {
                WearStatistics.overview(for: watches, period: period)
            }
            let money = MoneyFormatter(currencyCode: currency)
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    ScreenHeader(title: loc("Insights"))
                    collectionSection(insights, money)
                    performanceSection(insights, money)
                    usageSection(wear)
                    careSection(insights)
                    compositionSection(insights, money)
                    caveats(insights)
                }
                .padding(Spacing.xl)
                .frame(maxWidth: 900, alignment: .leading)
                .frame(maxWidth: .infinity)
                .tracksSavedData($revision)
            }
            .cabinetBackground()
        }
    }

    // MARK: Sections

    private func section<Content: View>(_ title: String, question: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.display(20)).accessibilityAddTraits(.isHeader)
                Text(question).font(.callout).foregroundStyle(.secondary)
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cabinetCard()
    }

    private let tiles = [GridItem(.adaptive(minimum: 190), alignment: .topLeading)]

    private func collectionSection(_ insights: CollectionInsights, _ money: MoneyFormatter) -> some View {
        section(loc("Collection"), question: loc("What do I own, and what is it worth?")) {
            LazyVGrid(columns: tiles, alignment: .leading, spacing: Spacing.l) {
                MetricView(title: loc("Watches"), value: "\(insights.summary.watchCount)")
                MetricView(title: loc("Portfolio Value"), value: money.string(from: insights.summary.currentValue), isSensitive: true)
                MetricView(title: loc("Invested Capital"), value: money.string(from: insights.summary.investedCapital), isSensitive: true)
                MetricView(
                    title: loc("Unrealized Gain/Loss"),
                    value: money.signedString(from: insights.summary.gainLoss),
                    detail: insights.summary.gainFraction.map { PercentageFormatter.signedString(fromFraction: $0) }, isSensitive: true)
                MetricView(title: loc("Average Watch Value"), value: insights.averageValue.map { money.string(from: $0) } ?? "—", isSensitive: true)
            }
        }
    }

    private func performanceSection(_ insights: CollectionInsights, _ money: MoneyFormatter) -> some View {
        section(loc("Performance"), question: loc("What has gained or lost value?")) {
            LazyVGrid(columns: tiles, alignment: .leading, spacing: Spacing.l) {
                figureTile(loc("Most Valuable"), insights.mostValuable, detail: { money.string(from: $0.value) })
                figureTile(loc("Highest Appreciation"), insights.highestAppreciation,
                           detail: { $0.fraction.map { PercentageFormatter.signedString(fromFraction: $0) } ?? "" })
                figureTile(loc("Largest Depreciation"), insights.largestDepreciation,
                           detail: { $0.fraction.map { PercentageFormatter.signedString(fromFraction: $0) } ?? "" })
            }
            .sensitive()
        }
    }

    private func usageSection(_ wear: WearOverview) -> some View {
        section(loc("Usage"), question: loc("What do I actually wear?")) {
            HStack {
                Spacer()
                Picker("Period", selection: $period) {
                    ForEach(InsightsPeriod.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            LazyVGrid(columns: tiles, alignment: .leading, spacing: Spacing.l) {
                MetricView(title: loc("Days Worn"), value: "\(wear.totalDays)", detail: wear.period.title)
                wearTile(loc("Most Worn"), wear.mostWorn)
                wearTile(loc("Least Worn"), wear.leastWorn)
            }
            WearCalendar(days: WearCalendar.days(for: owned))
            if wear.totalDays == 0 {
                Text("No wear logged in this period. Use Wear Today in the toolbar to start.")
                    .foregroundStyle(.secondary)
            } else {
                HorizontalBarChart(
                    items: wear.summaries.map {
                        BarItem(label: $0.name, value: Double($0.days),
                                valueText: "\(plural($0.days, "%lld day", "%lld days")) · \($0.share.formatted(.percent.precision(.fractionLength(0))))")
                    },
                    accessibilityTitle: "Wear distribution, \(wear.period.title)"
                )
                costPerWear(wear)
            }
        }
    }

    @ViewBuilder
    private func costPerWear(_ wear: WearOverview) -> some View {
        let rows = wear.summaries.filter { $0.costPerWear != nil }
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Cost per Wear").font(.headline).accessibilityAddTraits(.isHeader)
                Text("Purchase price divided by every day the watch has been worn.").font(.caption).foregroundStyle(.secondary)
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        HStack {
                            Text(row.name)
                            Spacer()
                            Text(MoneyFormatter(currencyCode: row.currency).string(from: row.costPerWear ?? 0)).monospacedDigit().sensitive()
                        }
                        .padding(.vertical, 5)
                        if row.id != rows.last?.id { Divider() }
                    }
                }
            }
        }
    }

    private func careSection(_ insights: CollectionInsights) -> some View {
        section(loc("Accuracy and Care"), question: loc("What runs best, and what needs attention next?")) {
            LazyVGrid(columns: tiles, alignment: .leading, spacing: Spacing.l) {
                accuracyTile(loc("Most Accurate"), insights.mostAccurate) { TimingRateFormatter.string(secondsPerDay: $0.rate) }
                accuracyTile(loc("Most Stable"), insights.mostStable) { figure in
                    figure.spread.map { "± \($0.formatted(.number.precision(.fractionLength(2)))) s" } ?? "" }
                if let next = insights.nextService {
                    tile(loc("Next Service"), title: next.watchName, detail: "\(next.title), \(next.date.formatted(date: .abbreviated, time: .omitted))") {
                        openWindow(id: WindowID.watchDetail, value: next.watchID)
                    }
                } else {
                    tile(loc("Next Service"), title: loc("None planned"), detail: loc("Add a reminder to track one"), action: nil)
                }
            }
            Text("Accuracy figures use only timing sessions with medium or high confidence.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func compositionSection(_ insights: CollectionInsights, _ money: MoneyFormatter) -> some View {
        section(loc("Composition"), question: loc("How is the collection made up?")) {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                chartBlock(loc("By Brand")) {
                    HorizontalBarChart(items: insights.brandAllocation.map { allocationItem($0, money) }, accessibilityTitle: loc("Value by brand")).sensitive()
                }
                chartBlock(loc("By Movement")) {
                    HorizontalBarChart(items: insights.movementAllocation.map { allocationItem($0, money) }, accessibilityTitle: loc("Value by movement type")).sensitive()
                }
                chartBlock(loc("Acquisitions by Year")) {
                    HorizontalBarChart(
                        items: insights.acquisitions.map {
                            BarItem(label: String($0.year), value: Double($0.count),
                                    valueText: plural($0.count, "%lld watch", "%lld watches") + ($0.spend > 0 ? " · \(money.string(from: $0.spend))" : ""))
                        },
                        accessibilityTitle: loc("Acquisitions by year")
                    )
                    .sensitive()
                }
            }
        }
    }

    @ViewBuilder
    private func caveats(_ insights: CollectionInsights) -> some View {
        let notes = [
            insights.summary.unvaluedCount > 0 ? plural(insights.summary.unvaluedCount, "%lld watch has no estimated value and is left out of value figures.", "%lld watches have no estimated value and are left out of value figures.") : nil,
            insights.summary.otherCurrencyCount > 0 ? plural(insights.summary.otherCurrencyCount, "%lld watch uses another currency and is left out. Currency conversion isn't available yet.", "%lld watches use another currency and are left out. Currency conversion isn't available yet.") : nil,
        ].compactMap { $0 }
        ForEach(notes, id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
    }

    // MARK: Pieces

    private func chartBlock<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func allocationItem(_ slice: AllocationSlice, _ money: MoneyFormatter) -> BarItem {
        BarItem(label: slice.label, value: NSDecimalNumber(decimal: slice.value).doubleValue,
                valueText: "\(money.string(from: slice.value)) · \(slice.share.formatted(.percent.precision(.fractionLength(0))))")
    }

    private func figureTile(_ title: String, _ figure: WatchFigure?, detail: (WatchFigure) -> String) -> some View {
        if let figure {
            tile(title, title: figure.name, detail: detail(figure)) { openWindow(id: WindowID.watchDetail, value: figure.id) }
        } else {
            tile(title, title: loc("None yet"), detail: loc("Needs a purchase price and an estimated value"), action: nil)
        }
    }

    private func accuracyTile(_ title: String, _ figure: AccuracyFigure?, detail: (AccuracyFigure) -> String) -> some View {
        if let figure {
            tile(title, title: figure.name, detail: detail(figure)) { openWindow(id: WindowID.watchDetail, value: figure.id) }
        } else {
            tile(title, title: loc("No data"), detail: loc("Needs a timing session of a day or more"), action: nil)
        }
    }

    private func wearTile(_ title: String, _ summary: WearSummary?) -> some View {
        if let summary {
            tile(title, title: summary.name, detail: plural(summary.days, "%lld day", "%lld days")) {
                openWindow(id: WindowID.watchDetail, value: summary.id)
            }
        } else {
            tile(title, title: "—", detail: title == loc("Least Worn") ? loc("Needs two watches owned for 30+ days") : loc("No wear logged"), action: nil)
        }
    }

    private func tile(_ caption: String, title: String, detail: String, action: (() -> Void)?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(caption).font(.caption).foregroundStyle(.secondary)
            if let action {
                Button(title, action: action).buttonStyle(.plain).foregroundStyle(Theme.accent).font(.display(17)).lineLimit(2).multilineTextAlignment(.leading)
            } else {
                Text(title).font(.title3).foregroundStyle(.secondary)
            }
            if !detail.isEmpty { Text(detail).font(.callout.monospacedDigit()).foregroundStyle(.secondary).lineLimit(2) }
        }
        .accessibilityElement(children: .combine)
    }
}
