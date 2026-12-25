import SwiftData
import SwiftUI

/// First screen ("Today"), laid out as the cover of the catalogue: the watch on your wrist, what the
/// collection is worth, and what needs doing.
struct OverviewView: View {
    @Bindable var router: AppRouter
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)])
    private var watches: [Watch]
    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKey.preferredCurrency) private var currency = CurrencyPreference.defaultCode
    /// The watch last chosen as today's, shown large when several are logged the same day.
    @AppStorage("today.wristWatch") private var wristWatchID = ""
    @State private var errorMessage: String?
    @State private var revision = 0
    @State private var summaryMemo = Memo<DataKey, PortfolioSummary>()
    @State private var attentionMemo = Memo<DataKey, [AttentionItem]>()
    @State private var agendaMemo = Memo<DataKey, CareAgenda>()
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
            let agenda = agendaMemo.get(key) { MaintenanceOverview.agenda(for: watches) }
            let points = historyMemo.get(key) {
                let history = PortfolioHistory.snapshots(from: watches, currency: currency)
                return ValueHistory.downsample(PortfolioHistory.series(history.items, range: .oneYear).points, maxCount: 80)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    ScreenHeader(title: Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)).localizedCapitalizedFirst,
                                 eyebrow: greeting)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: Spacing.xxl) {
                            plate.frame(width: 300, height: 330)
                            VStack(alignment: .leading, spacing: Spacing.m) {
                                wrist
                                Spacer(minLength: 0)
                                valueBlock(summary, points: points)
                            }
                            .frame(minWidth: 320, maxWidth: .infinity, maxHeight: 330, alignment: .topLeading)
                        }
                        VStack(alignment: .leading, spacing: Spacing.l) {
                            HStack(alignment: .top, spacing: Spacing.l) {
                                plate.frame(width: 190, height: 230)
                                wrist
                            }
                            valueBlock(summary, points: points)
                        }
                    }
                    tasks(agenda, others: attention.filter { [.staleValuation, .missingValuation, .noServiceHistory, .dreamTarget].contains($0.kind) })
                }
                .padding(Theme.margin)
                .frame(maxWidth: 1100, alignment: .leading)
                .frame(maxWidth: .infinity)
                .tracksSavedData($revision)
            }
            .cabinetBackground()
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

    private var wornToday: [Watch] { owned.filter { WearService.isWorn($0) } }

    private var wristWatch: Watch? {
        wornToday.first { $0.id.uuidString == wristWatchID } ?? wornToday.first
    }

    @ViewBuilder
    private var plate: some View {
        if let watch = wristWatch {
            Button { router.open(watch.id) } label: {
                WatchImageView(watch: watch, maxPixelSize: 900)
                    .clipShape(.rect(cornerRadius: Theme.plateRadius, style: .continuous))
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(watch.displayName)
        } else {
            ClockIllustration(size: 150)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.surface, in: .rect(cornerRadius: Theme.plateRadius, style: .continuous))
        }
    }

    @ViewBuilder
    private var wrist: some View {
        if let watch = wristWatch {
            VStack(alignment: .leading, spacing: Spacing.s - 2) {
                Text("Wearing today").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.accent)
                Eyebrow(watch.brand)
                Button { router.open(watch.id) } label: {
                    Text(watch.model).font(.display(40)).lineLimit(2).minimumScaleFactor(0.6).multilineTextAlignment(.leading)
                }
                .buttonStyle(.plain)
                if !watch.reference.isEmpty {
                    Text(watch.reference).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(Theme.ink3)
                }
                Text(wristDetail(watch)).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(2)
                HStack(spacing: Spacing.s) {
                    Button("Check Accuracy") { router.activeSheet = .timing(watch.id) }
                        .buttonStyle(.cabinetPrimary)
                    wearMenu(loc("Change Watch"))
                }
                .controlSize(.large)
                .padding(.top, Spacing.m)
            }
        } else {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("What are you wearing?").font(.display(28))
                Text("Choose a watch to log it.").font(.system(size: 13)).foregroundStyle(.secondary)
                wearMenu(loc("Choose Watch…")).controlSize(.large).padding(.top, Spacing.s)
                ScrollView(.horizontal) {
                    HStack(spacing: Spacing.m) {
                        ForEach(owned, id: \.id) { watch in
                            Button { choose(watch) } label: {
                                VStack(alignment: .leading, spacing: Spacing.s - 2) {
                                    WatchThumbnail(watch: watch, size: 72)
                                    Text(watch.model).font(.caption).lineLimit(1).frame(width: 72, alignment: .leading)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(watch.displayName)
                        }
                    }
                    .padding(.bottom, Spacing.s)
                }
                .padding(.top, Spacing.s)
            }
        }
    }

    private func wristDetail(_ watch: Watch) -> String {
        var parts = [plural(WearStatistics.daysWornThisYear(watch), "%lld day this year", "%lld days this year")]
        if let rate = watch.latestTimingRate { parts.append(TimingRateFormatter.string(secondsPerDay: rate)) }
        let others = wornToday.count - 1
        if others > 0 { parts.append(plural(others, "and %lld more watch", "and %lld more watches")) }
        return parts.joined(separator: " · ")
    }

    private func wearMenu(_ title: String) -> some View {
        Menu(title) {
            ForEach(owned, id: \.id) { watch in
                Button(watch.displayName) { choose(watch) }
            }
            if wristWatch != nil {
                Divider()
                Menu("Also Wearing") {
                    ForEach(owned, id: \.id) { watch in
                        Toggle(watch.displayName, isOn: Binding(
                            get: { WearService.isWorn(watch) },
                            set: { _ in toggle(watch) }
                        ))
                    }
                }
            }
        }
        .menuStyle(.button)
        .buttonStyle(.cabinet)
        .fixedSize()
    }

    /// "Change" means change: the chosen watch replaces the one on show. A wear the owner annotated
    /// (note or times) is kept, so nothing typed is ever thrown away.
    private func choose(_ watch: Watch) {
        do {
            if let current = wristWatch, current.id != watch.id,
               let log = WearService.log(for: current, on: .now),
               log.notes.isEmpty, log.startTime == nil, log.endTime == nil {
                try WearService.remove(log, in: context)
            }
            try WearService.wear(watch, in: context)
            wristWatchID = watch.id.uuidString
            Haptics.tap()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func toggle(_ watch: Watch) {
        do {
            try WearService.toggleToday(watch, in: context)
            Haptics.tap()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Value

    private func valueBlock(_ summary: PortfolioSummary, points: [ValuePoint]) -> some View {
        let money = MoneyFormatter(currencyCode: summary.currency)
        return VStack(alignment: .leading, spacing: Spacing.m) {
            Hairline()
            HStack(alignment: .bottom, spacing: Spacing.l) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(plural(summary.watchCount, "Your collection · %lld watch", "Your collection · %lld watches"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    Text(money.string(from: summary.currentValue))
                        .font(.figure(38))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .sensitive()
                    Text(locf("%@ since purchase", money.signedString(from: summary.gainLoss)))
                        .font(.system(size: 13).monospacedDigit())
                        .foregroundStyle(summary.gainLoss >= 0 ? Theme.good : Theme.overdue)
                        .lineLimit(1)
                        .sensitive()
                }
                .layoutPriority(1)
                if points.count > 1 {
                    Button { router.section = .insights } label: {
                        VStack(alignment: .trailing, spacing: Spacing.xs) {
                            Sparkline(points: points, height: 52).sensitive()
                            Text("Past year · See Insights").font(.system(size: 11.5)).foregroundStyle(Theme.accent).lineLimit(1)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .frame(minWidth: 110, maxWidth: 240)
                }
            }
            ForEach(notes(for: summary), id: \.self) { note in
                Text(note).font(.caption).foregroundStyle(.secondary)
            }
        }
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

    /// The same list, in the same order and count, as Care and the sidebar badge.
    private func tasks(_ agenda: CareAgenda, others: [AttentionItem]) -> some View {
        let items = agenda.now + agenda.upcoming
        let shown = Array(items.prefix(Self.visibleTasks))
        return VStack(alignment: .leading, spacing: 0) {
            ChapterHeading(title: items.isEmpty ? loc("All up to date") : plural(items.count, "%lld thing to do", "%lld things to do")) {
                Button("See All") { router.section = .maintenance }.buttonStyle(.cabinetLink)
            }
            .padding(.bottom, Spacing.xs)
            ForEach(shown) { item in
                WatchTaskRow(watch: item.watch, reason: short(item), reasonColor: tint(for: item)) {
                    router.open(item.watch.id)
                } actions: {
                    action(item)
                }
                Hairline()
            }
            if !others.isEmpty {
                Button {
                    router.section = .maintenance
                } label: {
                    Text(plural(others.count, "%lld note about values and wanted watches", "%lld notes about values and wanted watches"))
                }
                .buttonStyle(.cabinetLink)
                .padding(.top, Spacing.m)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func action(_ item: CareItem) -> some View {
        switch item.kind {
        case .measurement, .timing:
            Button("Measure") { router.activeSheet = .timing(item.watch.id) }.buttonStyle(.cabinetLink)
        case .task:
            Button("Log Service") { router.activeSheet = .serviceRecord(item.watch.id) }.buttonStyle(.cabinetLink)
        }
    }

    /// One line: Care has the full explanation.
    private func short(_ item: CareItem) -> String {
        if case .timing = item.kind, let rate = item.watch.latestTimingRate {
            return locf("Check accuracy: %@", TimingRateFormatter.string(secondsPerDay: rate))
        }
        return item.reason
    }

    private func tint(for item: CareItem) -> Color {
        if item.isOverdue { return Theme.overdue }
        switch item.kind {
        case .measurement, .timing: return Theme.soon
        case .task: return Theme.ink2
        }
    }
}

extension String {
    /// "viernes, 25 de diciembre" → "Viernes, 25 de diciembre": only the first letter.
    var localizedCapitalizedFirst: String { prefix(1).localizedUppercase + dropFirst() }
}
