import SwiftData
import SwiftUI

/// Collection analytics set as a yearbook: full width, chapters opened by a rule, watches shown in
/// pictures. A figure appears only when the data behind it exists.
struct InsightsView: View {
    @Bindable var router: AppRouter
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)]) private var watches: [Watch]
    @AppStorage(SettingsKey.preferredCurrency) private var currency = CurrencyPreference.defaultCode
    @AppStorage(SettingsKey.insightsPeriod) private var period: InsightsPeriod = .thisYear

    @State private var revision = 0
    @State private var insightsMemo = Memo<DataKey, CollectionInsights>()
    @State private var wearMemo = Memo<WearKey, WearOverview>()
    @State private var seriesMemo = Memo<DataKey, [ValuePoint]>()

    private struct DataKey: Equatable { var revision: Int; var count: Int; var currency: String }
    private struct WearKey: Equatable { var data: DataKey; var period: InsightsPeriod; var day: Date }

    private var owned: [Watch] { watches.filter { $0.ownershipStatus == .owned } }

    private let threeColumns = [GridItem(.adaptive(minimum: 230), spacing: Spacing.xl, alignment: .topLeading)]
    private let twoColumns = [GridItem(.adaptive(minimum: 340), spacing: Spacing.xxl, alignment: .topLeading)]

    var body: some View {
        if owned.isEmpty {
            NoWatchesView(router: router)
        } else {
            let key = DataKey(revision: revision, count: watches.count, currency: currency)
            let insights = insightsMemo.get(key) { CollectionInsightsCalculator.compute(for: watches, currency: currency) }
            let wear = wearMemo.get(WearKey(data: key, period: period, day: Calendar.current.startOfDay(for: .now))) {
                WearStatistics.overview(for: watches, period: period)
            }
            let history = seriesMemo.get(key) {
                PortfolioHistory.series(PortfolioHistory.snapshots(from: watches, currency: currency).items, range: .all).points
            }
            let money = MoneyFormatter(currencyCode: currency)
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xxl + Spacing.l) {
                    ScreenHeader(title: loc("Insights"), eyebrow: plural(insights.summary.watchCount, "%lld watch", "%lld watches"))
                    collectionSection(insights, history, money)
                    performanceSection(insights, money)
                    usageSection(wear)
                    careSection(insights)
                    compositionSection(insights, money)
                    caveats(insights)
                }
                .padding(Theme.margin)
                .frame(maxWidth: 1100, alignment: .leading)
                .frame(maxWidth: .infinity)
                .tracksSavedData($revision)
            }
            .cabinetBackground()
        }
    }

    // MARK: Sections

    private func chapter<Trailing: View, Content: View>(
        _ title: String, @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            ChapterHeading(title: title, trailing: trailing)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chapter<Content: View>(_ title: String, note: String, @ViewBuilder content: () -> Content) -> some View {
        chapter(title, trailing: { Text(note).lineLimit(1) }, content: content)
    }

    private func collectionSection(_ insights: CollectionInsights, _ history: [ValuePoint], _ money: MoneyFormatter) -> some View {
        chapter(loc("Collection"), note: loc("What do I own, and what is it worth?")) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .bottom, spacing: Spacing.xxl + Spacing.l) {
                    headlineValue(insights, money)
                    supportingFigures(insights, money)
                }
                VStack(alignment: .leading, spacing: Spacing.l) {
                    headlineValue(insights, money)
                    supportingFigures(insights, money)
                }
            }
            if history.count > 1 {
                ValueChart(points: history, currencyCode: currency, height: 180).sensitive()
            }
        }
    }

    private func headlineValue(_ insights: CollectionInsights, _ money: MoneyFormatter) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Portfolio Value").font(.system(size: 11.5)).foregroundStyle(Theme.ink2)
            Text(money.string(from: insights.summary.currentValue)).font(.figure(44)).lineLimit(1).fixedSize().sensitive()
        }
        .accessibilityElement(children: .combine)
    }

    private func supportingFigures(_ insights: CollectionInsights, _ money: MoneyFormatter) -> some View {
        HStack(alignment: .top, spacing: Spacing.xxl) {
            figure(loc("Invested Capital"), money.string(from: insights.summary.investedCapital))
            figure(loc("Unrealized Gain/Loss"), money.signedString(from: insights.summary.gainLoss),
                   detail: insights.summary.gainFraction.map { PercentageFormatter.signedString(fromFraction: $0) },
                   color: insights.summary.gainLoss > 0 ? Theme.good : Theme.ink)
            figure(loc("Average Watch Value"), insights.averageValue.map { money.string(from: $0) } ?? "—")
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func figure(_ title: String, _ value: String, detail: String? = nil, color: Color = Theme.ink) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11.5)).foregroundStyle(Theme.ink2)
            Text(value).font(.figure(20)).foregroundStyle(color).sensitive()
            if let detail { Text(detail).font(.system(size: 11.5).monospacedDigit()).foregroundStyle(Theme.ink2) }
        }
        .accessibilityElement(children: .combine)
    }

    private func performanceSection(_ insights: CollectionInsights, _ money: MoneyFormatter) -> some View {
        chapter(loc("Performance"), note: loc("What has gained or lost value?")) {
            LazyVGrid(columns: threeColumns, alignment: .leading, spacing: Spacing.xl) {
                if let top = insights.mostValuable {
                    feature(loc("Most Valuable"), id: top.id, name: top.name, value: money.string(from: top.value), isMoney: true)
                } else {
                    placeholder(loc("Most Valuable"), loc("Needs a purchase price and an estimated value"))
                }
                if let up = insights.highestAppreciation {
                    feature(loc("Highest Appreciation"), id: up.id, name: up.name, value: percent(up.fraction), color: Theme.good)
                } else {
                    placeholder(loc("Highest Appreciation"), loc("Needs a purchase price and an estimated value"))
                }
                if let down = insights.largestDepreciation {
                    feature(loc("Largest Depreciation"), id: down.id, name: down.name, value: percent(down.fraction), color: Theme.overdue)
                } else {
                    placeholder(loc("Largest Depreciation"), loc("Needs a purchase price and an estimated value"))
                }
            }
        }
    }

    private func percent(_ fraction: Double?) -> String {
        fraction.map { PercentageFormatter.signedString(fromFraction: $0) } ?? "—"
    }

    private func usageSection(_ wear: WearOverview) -> some View {
        chapter(loc("Usage"), trailing: {
            Picker("Period", selection: $period) {
                ForEach(InsightsPeriod.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }) {
            Text("What do I actually wear?").font(.system(size: 13)).foregroundStyle(Theme.ink2)
            LazyVGrid(columns: threeColumns, alignment: .leading, spacing: Spacing.xl) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Days Worn").font(.system(size: 11.5)).foregroundStyle(Theme.ink2)
                    Text("\(wear.totalDays)").font(.figure(44))
                    Text(wear.period.title).font(.system(size: 11.5)).foregroundStyle(Theme.ink2)
                }
                .accessibilityElement(children: .combine)
                if let most = wear.mostWorn {
                    feature(loc("Most Worn"), id: most.id, name: most.name, value: plural(most.days, "%lld day", "%lld days"))
                } else {
                    placeholder(loc("Most Worn"), loc("No wear logged"))
                }
                if let least = wear.leastWorn {
                    feature(loc("Least Worn"), id: least.id, name: least.name, value: plural(least.days, "%lld day", "%lld days"))
                } else {
                    placeholder(loc("Least Worn"), loc("Needs two watches owned for 30+ days"))
                }
            }
            if wear.totalDays == 0 {
                HStack(spacing: Spacing.m) {
                    Text("No wear logged in this period. Mark what you're wearing on Today.").foregroundStyle(Theme.ink2)
                    Button("Go to Today") { router.go(to: .overview) }.buttonStyle(.cabinetLink)
                }
            }
            WearCalendar(days: WearCalendar.days(for: owned))
            if wear.totalDays > 0 {
                LazyVGrid(columns: twoColumns, alignment: .leading, spacing: Spacing.xl) {
                    ranking(wear)
                    costPerWear(wear)
                }
                .padding(.top, Spacing.s)
            }
        }
    }

    private func ranking(_ wear: WearOverview) -> some View {
        let top = Double(max(wear.summaries.map(\.days).max() ?? 1, 1))
        return VStack(alignment: .leading, spacing: 0) {
            subheading(loc("Wear distribution"))
            ForEach(wear.summaries) { summary in
                watchRow(summary.id, name: summary.name) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(summary.name).font(.display(14)).lineLimit(1)
                            Spacer(minLength: Spacing.s)
                            Text("\(plural(summary.days, "%lld day", "%lld days")) · \(summary.share.formatted(.percent.precision(.fractionLength(0))))")
                                .font(.system(size: 12).monospacedDigit()).foregroundStyle(Theme.ink2).lineLimit(1)
                        }
                        GeometryReader { proxy in
                            Rectangle().fill(Theme.accent)
                                .frame(width: summary.days > 0 ? max(proxy.size.width * Double(summary.days) / top, 3) : 0)
                        }
                        .frame(height: 3)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func costPerWear(_ wear: WearOverview) -> some View {
        let rows = wear.summaries.filter { $0.costPerWear != nil }
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                subheading(loc("Cost per Wear"))
                ForEach(rows) { row in
                    watchRow(row.id, name: row.name) {
                        HStack {
                            Text(row.name).font(.display(14)).lineLimit(1)
                            Spacer()
                            Text(MoneyFormatter(currencyCode: row.currency).string(from: row.costPerWear ?? 0))
                                .monospacedDigit().sensitive()
                        }
                    }
                }
                Text("Purchase price divided by every day the watch has been worn.")
                    .font(.system(size: 11.5)).foregroundStyle(Theme.ink3).padding(.top, Spacing.s)
            }
        }
    }

    private func careSection(_ insights: CollectionInsights) -> some View {
        chapter(loc("Accuracy and Care"), note: loc("What runs best, and what needs attention next?")) {
            LazyVGrid(columns: threeColumns, alignment: .leading, spacing: Spacing.xl) {
                if let best = insights.mostAccurate {
                    feature(loc("Most Accurate"), id: best.id, name: best.name, value: TimingRateFormatter.string(secondsPerDay: best.rate))
                } else {
                    placeholder(loc("Most Accurate"), loc("Needs a timing session of a day or more"))
                }
                if let stable = insights.mostStable {
                    feature(loc("Most Stable"), id: stable.id, name: stable.name,
                            value: stable.spread.map { "± \($0.formatted(.number.precision(.fractionLength(2)))) s" } ?? "—")
                } else {
                    placeholder(loc("Most Stable"), loc("Needs a timing session of a day or more"))
                }
                if let next = insights.nextService {
                    feature(loc("Next Service"), id: next.watchID, name: next.watchName,
                            value: "\(next.title), \(next.date.formatted(date: .abbreviated, time: .omitted))", valueSize: 13)
                } else {
                    placeholder(loc("Next Service"), loc("Add a reminder to track one"))
                }
            }
            Text("Accuracy figures use only timing sessions with medium or high confidence.")
                .font(.system(size: 11.5)).foregroundStyle(Theme.ink3)
        }
    }

    private func compositionSection(_ insights: CollectionInsights, _ money: MoneyFormatter) -> some View {
        chapter(loc("Composition"), note: loc("How is the collection made up?")) {
            LazyVGrid(columns: twoColumns, alignment: .leading, spacing: Spacing.xxl) {
                chartBlock(loc("By Brand")) {
                    HorizontalBarChart(items: insights.brandAllocation.map { allocationItem($0, money) },
                                       accessibilityTitle: loc("Value by brand"), sensitiveValues: true)
                }
                chartBlock(loc("By Movement")) {
                    HorizontalBarChart(items: insights.movementAllocation.map { allocationItem($0, money) },
                                       accessibilityTitle: loc("Value by movement type"), sensitiveValues: true)
                }
                chartBlock(loc("Acquisitions by Year")) {
                    HorizontalBarChart(
                        items: insights.acquisitions.map {
                            BarItem(label: String($0.year), value: Double($0.count),
                                    valueText: $0.spend > 0 ? money.string(from: $0.spend) : "",
                                    detail: plural($0.count, "%lld watch", "%lld watches"))
                        },
                        accessibilityTitle: loc("Acquisitions by year"), sensitiveValues: true
                    )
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
        if !notes.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ForEach(notes, id: \.self) { Text($0).font(.system(size: 11.5)).foregroundStyle(Theme.ink3) }
            }
        }
    }

    // MARK: Pieces

    private func subheading(_ title: String) -> some View {
        Text(title).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Theme.ink2)
            .padding(.bottom, Spacing.s)
            .accessibilityAddTraits(.isHeader)
    }

    private func chartBlock<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            subheading(title)
            content()
        }
    }

    private func allocationItem(_ slice: AllocationSlice, _ money: MoneyFormatter) -> BarItem {
        BarItem(label: slice.label, value: NSDecimalNumber(decimal: slice.value).doubleValue,
                valueText: money.string(from: slice.value),
                detail: slice.share.formatted(.percent.precision(.fractionLength(0))))
    }

    /// A watch that stands for an answer: its picture, its name and the figure.
    private func feature(_ caption: String, id: UUID, name: String, value: String, isMoney: Bool = false,
                         color: Color = Theme.ink, valueSize: CGFloat = 20) -> some View {
        Button { router.open(id) } label: {
            HStack(alignment: .top, spacing: Spacing.m) {
                thumbnail(id, size: 80)
                VStack(alignment: .leading, spacing: 3) {
                    Text(caption).font(.system(size: 11.5)).foregroundStyle(Theme.ink2)
                    Text(name).font(.display(17)).lineLimit(2).multilineTextAlignment(.leading)
                    Group {
                        if isMoney { Text(value).sensitive() } else { Text(value) }
                    }
                    .font(valueSize >= 20 ? .figure(valueSize) : .system(size: valueSize))
                    .foregroundStyle(color)
                    .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private func placeholder(_ caption: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(caption).font(.system(size: 11.5)).foregroundStyle(Theme.ink2)
            Text("—").font(.figure(20)).foregroundStyle(Theme.ink3)
            Text(detail).font(.system(size: 11.5)).foregroundStyle(Theme.ink3)
        }
        .accessibilityElement(children: .combine)
    }

    private func watchRow<Content: View>(_ id: UUID, name: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            Hairline()
            Button { router.open(id) } label: {
                HStack(spacing: Spacing.m) {
                    thumbnail(id, size: 36)
                    content()
                }
                .padding(.vertical, Spacing.s)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private func thumbnail(_ id: UUID, size: CGFloat) -> some View {
        if let watch = owned.first(where: { $0.id == id }) {
            WatchThumbnail(watch: watch, size: size)
        }
    }
}
