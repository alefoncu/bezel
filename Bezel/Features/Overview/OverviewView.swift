import SwiftData
import SwiftUI

/// First screen ("Today"): the watch on your wrist, what the collection is worth, and what needs doing.
struct OverviewView: View {
    @Bindable var router: AppRouter
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)])
    private var watches: [Watch]
    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKey.preferredCurrency) private var currency = CurrencyPreference.defaultCode
    @State private var errorMessage: String?
    @State private var revision = 0
    @State private var summaryMemo = Memo<DataKey, PortfolioSummary>()
    @State private var attentionMemo = Memo<DataKey, [AttentionItem]>()
    @State private var historyMemo = Memo<DataKey, [ValuePoint]>()

    private static let visibleTasks = 4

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
            let points = historyMemo.get(key) {
                let history = PortfolioHistory.snapshots(from: watches, currency: currency)
                return ValueHistory.downsample(PortfolioHistory.series(history.items, range: .oneYear).points, maxCount: 80)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l + 2) {
                    ScreenHeader(title: greeting, eyebrow: Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: Spacing.l) {
                            wristHero.frame(minWidth: 420)
                            valueCard(summary, points: points).frame(minWidth: 260, maxWidth: 380)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        VStack(spacing: Spacing.l) {
                            wristHero
                            valueCard(summary, points: points)
                        }
                    }
                    tasksCard(attention)
                }
                .padding(Spacing.xl)
                .frame(maxWidth: 1100, alignment: .leading)
                .frame(maxWidth: .infinity)
                .tracksSavedData($revision)
            }
            .alert("Couldn't Update Wear", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<13: loc("Good morning")
        case 13..<21: loc("Good afternoon")
        default: loc("Good evening")
        }
    }

    // MARK: - On the wrist

    @ViewBuilder
    private var wristHero: some View {
        let worn = owned.filter { WearService.isWorn($0) }
        Group {
            if let watch = worn.first {
                hero(watch, others: worn.count - 1)
            } else {
                chooser
            }
        }
        .frame(maxWidth: .infinity, minHeight: 300, maxHeight: .infinity, alignment: .topLeading)
        .background {
            RadialGradient(colors: [Theme.stageCentre, Theme.surface], center: UnitPoint(x: 0.74, y: 0.45),
                           startRadius: 0, endRadius: 460)
        }
        .clipShape(.rect(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.hairline))
    }

    private func hero(_ watch: Watch, others: Int) -> some View {
        HStack(spacing: Spacing.s) {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Eyebrow(loc("Wearing today"), color: Theme.accent)
                Spacer(minLength: Spacing.m)
                Eyebrow(watch.brand)
                Button { router.open(watch.id) } label: {
                    Text(watch.model).font(.display(34)).lineLimit(3).minimumScaleFactor(0.7).multilineTextAlignment(.leading)
                }
                .buttonStyle(.plain)
                Text(heroDetail(watch, others: others)).font(.system(size: 13)).foregroundStyle(.secondary)
                Spacer(minLength: Spacing.m)
                HStack(spacing: Spacing.s) {
                    wearMenu(loc("Change"))
                    Button("Measure") { router.activeSheet = .timing(watch.id) }
                }
                .buttonStyle(.cabinet)
                .controlSize(.large)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button { router.open(watch.id) } label: {
                WatchImageView(watch: watch, maxPixelSize: 720)
                    .mask(RadialGradient(colors: [.black, .black, .clear], center: .center, startRadius: 0, endRadius: 160))
                    .frame(width: 250, height: 270)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(watch.displayName)
        }
        .padding(Spacing.xl - 2)
    }

    private func heroDetail(_ watch: Watch, others: Int) -> String {
        var parts = [plural(WearStatistics.daysWornThisYear(watch), "%lld day this year", "%lld days this year")]
        if let rate = watch.latestTimingRate { parts.append(TimingRateFormatter.string(secondsPerDay: rate)) }
        if others > 0 { parts.append(plural(others, "and %lld more watch", "and %lld more watches")) }
        return parts.joined(separator: " · ")
    }

    /// Nothing logged yet today: the collection itself is the picker.
    private var chooser: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Eyebrow(loc("Wearing today"), color: Theme.accent)
            Text("What are you wearing?").font(.display(28))
            Text("Choose a watch to log it.").font(.system(size: 13)).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            ScrollView(.horizontal) {
                HStack(spacing: Spacing.m) {
                    ForEach(owned, id: \.id) { watch in
                        Button { toggleWear(watch) } label: {
                            VStack(spacing: Spacing.s) {
                                WatchThumbnail(watch: watch, size: 104)
                                Text(watch.model).font(.caption.weight(.medium)).lineLimit(1).frame(width: 104)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(watch.displayName)
                    }
                }
            }
            .scrollIndicators(.never)
        }
        .padding(Spacing.xl - 2)
    }

    private func wearMenu(_ title: String) -> some View {
        Menu(title) {
            ForEach(owned, id: \.id) { watch in
                Toggle(watch.displayName, isOn: Binding(
                    get: { WearService.isWorn(watch) },
                    set: { _ in toggleWear(watch) }
                ))
            }
        }
        .menuStyle(.button)
        .fixedSize()
    }

    private func toggleWear(_ watch: Watch) {
        do {
            try WearService.toggleToday(watch, in: context)
            Haptics.tap()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Value

    private func valueCard(_ summary: PortfolioSummary, points: [ValuePoint]) -> some View {
        let money = MoneyFormatter(currencyCode: summary.currency)
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(plural(summary.watchCount, "Your collection · %lld watch", "Your collection · %lld watches"))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Text(money.string(from: summary.currentValue))
                .font(.figure(44))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .sensitive()
            Text(locf("%@ since purchase", money.signedString(from: summary.gainLoss)))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(summary.gainLoss >= 0 ? Theme.good : Theme.overdue)
                .sensitive()
            ForEach(notes(for: summary), id: \.self) { note in
                Text(note).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: Spacing.s)
            if points.count > 1 {
                Sparkline(points: points, height: 90, filled: true).sensitive()
            }
            HStack {
                Text("Past year").foregroundStyle(.secondary)
                Spacer()
                Button("See Insights") { router.section = .insights }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.accent)
                    .fontWeight(.semibold)
            }
            .font(.system(size: 12))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .cabinetCard(radius: 22)
    }

    private func notes(for summary: PortfolioSummary) -> [String] {
        var notes: [String] = []
        if summary.unvaluedCount > 0 {
            notes.append(plural(summary.unvaluedCount, "%lld watch without a value isn't counted.", "%lld watches without a value aren't counted."))
        }
        if summary.otherCurrencyCount > 0 {
            notes.append(plural(summary.otherCurrencyCount, "%lld watch in another currency isn't counted.", "%lld watches in another currency aren't counted."))
        }
        return notes
    }

    // MARK: - What needs doing

    private func tasksCard(_ items: [AttentionItem]) -> some View {
        let shown = Array(items.prefix(Self.visibleTasks))
        let byID = Dictionary(watches.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(items.isEmpty ? loc("All up to date") : plural(items.count, "%lld thing to do", "%lld things to do"))
                    .font(.display(20))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("See Care") { router.section = .maintenance }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .padding(.bottom, Spacing.s)
            ForEach(shown) { item in
                if let watch = byID[item.watchID] {
                    WatchTaskRow(watch: watch, reason: item.reason, reasonColor: tint(for: item.kind)) {
                        router.open(watch.id)
                    } actions: {
                        actionButton(item, watch: watch, prominent: item.id == shown.first?.id)
                            .controlSize(.large)
                    }
                    if item.id != shown.last?.id { Divider() }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cabinetCard(radius: 22)
    }

    private func actionButton(_ item: AttentionItem, watch: Watch, prominent: Bool) -> some View {
        Group {
            switch item.kind {
            case .timingInProgress, .timingChange:
                Button("Measure") { router.activeSheet = .timing(watch.id) }
            case .serviceOverdue, .serviceDue, .noServiceHistory:
                Button("Log Service") { router.activeSheet = .serviceRecord(watch.id) }
            case .staleValuation, .missingValuation:
                Button("Add Value") { router.activeSheet = .recordValuation(watch.id) }
            case .dreamTarget:
                Button("View") { router.open(watch.id) }
            }
        }
        .buttonStyle(CabinetButtonStyle(prominent: prominent))
    }

    private func tint(for kind: AttentionItem.Kind) -> Color {
        switch kind {
        case .serviceOverdue: Theme.overdue
        case .timingInProgress, .timingChange: Theme.soon
        case .dreamTarget: Theme.good
        case .serviceDue, .staleValuation, .missingValuation, .noServiceHistory: .secondary
        }
    }
}
