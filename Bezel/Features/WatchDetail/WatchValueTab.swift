import SwiftData
import SwiftUI

/// Purchase, market and insurance values are kept apart: they are not interchangeable.
struct WatchValueTab: View {
    let watch: Watch
    @Environment(\.modelContext) private var context
    @Environment(\.services) private var services
    @AppStorage(SettingsKey.watchValueRange) private var range: HistoryRange = .all
    @State private var showAllHistory = false
    @State private var showsHistory = false
    @State private var isRecording = false
    @State private var isRefreshing = false
    @State private var refreshMessage: String?
    @State private var pointToDelete: PricePoint?
    @State private var errorMessage: String?

    private var history: [PricePoint] {
        watch.allPricePoints.sorted { $0.date > $1.date }
    }

    private var latestEstimate: PricePoint? {
        MarketValueService.currentEstimate(of: watch)
    }

    var body: some View {
        if watch.ownershipStatus == .dream { dreamBody } else { ownedBody }
    }

    private var dreamBody: some View {
        let status = watch.dreamTargetStatus
        let currency = watch.valuationCurrency
        return VStack(alignment: .leading, spacing: Spacing.xxl) {
            chartSection

            DetailSection(title: loc("Target"), rows: [
                (loc("Target Price"), watch.dreamTarget.map { money($0, currency) }),
                (loc("Distance to Target"), status.summary(currencyCode: currency)),
            ], footnote: loc("The price you'd be glad to see this watch reach."), sensitiveLabels: [loc("Target Price"), loc("Distance to Target")])

            DetailSection(title: loc("Market Value"), rows: [
                (loc("Estimated Market Value"), watch.currentEstimatedValue.map { money($0, currency) }),
                (loc("As of"), latestEstimate?.date.formatted(date: .abbreviated, time: .omitted)),
                (loc("Source"), latestEstimate.map(PriceSourceLabel.text(for:))),
                (loc("Value When Added"), watch.dreamMetadata?.valueWhenAdded.map { money($0, currency) }),
                (loc("Change Since Added"), watch.dreamChangeSinceAdded.map { change in
                    "\(MoneyFormatter(currencyCode: currency).signedString(from: change))" + (watch.dreamChangeFraction.map { " (\(PercentageFormatter.signedString(fromFraction: $0)))" } ?? "")
                }),
            ], footnote: marketFootnote, sensitiveLabels: [loc("Estimated Market Value"), loc("Gain/Loss"), loc("Value When Added"), loc("Change Since Added")])

            historySection
        }
        .modifier(ValueTabSheets(watch: watch, isRecording: $isRecording, pointToDelete: $pointToDelete, errorMessage: $errorMessage, deletePoint: deletePoint))
    }

    private var ownedBody: some View {
        VStack(alignment: .leading, spacing: Spacing.xxl) {
            chartSection

            DetailSection(title: loc("Purchase Value"), rows: [
                (loc("Purchase Price"), watch.purchasePrice.map { money($0, watch.purchaseCurrency) }),
                (loc("Purchase Date"), watch.purchaseDate?.formatted(date: .abbreviated, time: .omitted)),
            ], footnote: loc("What you paid. This is a fact you recorded, not an estimate."), sensitiveLabels: [loc("Purchase Price")])

            DetailSection(title: loc("Market Value"), rows: [
                (loc("Estimated Market Value"), watch.currentEstimatedValue.map { money($0, watch.valuationCurrency) }),
                (loc("As of"), latestEstimate?.date.formatted(date: .abbreviated, time: .omitted)),
                (loc("Source"), latestEstimate.map(PriceSourceLabel.text(for:))),
                (loc("Gain/Loss"), gainText),
            ], footnote: marketFootnote, sensitiveLabels: [loc("Estimated Market Value"), loc("Gain/Loss"), loc("Value When Added"), loc("Change Since Added")])

            DetailSection(title: loc("Insurance Value"), rows: [
                (loc("Insurance Value"), watch.insuranceValue.map { money($0, watch.valuationCurrency) }),
            ], footnote: loc("The amount you insure it for. It is not a market value."), sensitiveLabels: [loc("Insurance Value")])

            historySection
        }
        .modifier(ValueTabSheets(watch: watch, isRecording: $isRecording, pointToDelete: $pointToDelete, errorMessage: $errorMessage, deletePoint: deletePoint))
    }

    /// Owned watches show what was paid; dream watches show the target.
    private var referenceLine: (value: Double, label: String)? {
        if watch.ownershipStatus == .dream {
            return watch.dreamTarget.map { (NSDecimalNumber(decimal: $0).doubleValue, loc("Target")) }
        }
        return watch.purchasePrice.flatMap { price in
            watch.purchaseCurrency == watch.valuationCurrency ? (NSDecimalNumber(decimal: price).doubleValue, loc("Purchase")) : nil
        }
    }

    private var chartSection: some View {
        let all = ValueHistory.points(for: watch)
        let visible = ValueHistory.downsample(ValueHistory.clip(all, to: range, now: .now), maxCount: 200)
        return VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Estimated Value").font(.system(size: 13, weight: .semibold)).accessibilityAddTraits(.isHeader)
            RangePicker(range: $range)
            HStack {
                if !watch.reference.trimmed.isEmpty, services.marketData.id == "dials" {
                    Button("Refresh Market Price", systemImage: "arrow.clockwise") { Task { await refreshMarket() } }
                        .disabled(isRefreshing)
                }
                Button("Record Valuation…", systemImage: "plus") { isRecording = true }
            }
            if let refreshMessage { Text(refreshMessage).font(.callout).foregroundStyle(.secondary) }
            ValueChart(
                points: visible,
                currencyCode: watch.valuationCurrency,
                reference: referenceLine,
                allowsExpand: true
            )
            .sensitive()
            if MarketValueService.isStale(watch), let latest = MarketValueService.latestEstimate(of: watch) {
                Label("The latest estimate is from \(RelativeDateFormatter.string(from: latest.date)). Record a new valuation to keep this current.",
                      systemImage: "clock.badge.exclamationmark")
                    .font(.callout)
                    .foregroundStyle(Theme.soon)
            }
        }
    }

    private var marketFootnote: String {
        if latestEstimate?.source == .listingMarket {
            return loc("Dials reports the median of current asking prices. The date shows when Bezel checked.")
        }
        return loc("Market values are estimates, not transaction prices.")
    }

    private func refreshMarket() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        refreshMessage = nil
        defer { isRefreshing = false }
        let previous = watch.currentEstimatedValue
        do {
            let result = try await MarketValueService.refresh(watch, using: services.marketData, in: context)
            await PriceAlertService.evaluate(watch, previous: previous, scheduler: services.notifications)
            refreshMessage = result == nil
                ? loc("Dials has no asking price for this reference and currency.")
                : loc("Market price checked.")
        } catch {
            refreshMessage = loc("Couldn't reach market data. The last value is still available.")
        }
    }

    private func deletePoint() {
        guard let point = pointToDelete else { return }
        pointToDelete = nil
        do { try MarketValueService.deleteEstimate(point, in: context) } catch { errorMessage = error.localizedDescription }
    }

    private var gainText: String? {
        if let gain = watch.gainLoss, let fraction = watch.gainFraction {
            return "\(MoneyFormatter(currencyCode: watch.valuationCurrency).signedString(from: gain)) (\(PercentageFormatter.signedString(fromFraction: fraction)))"
        }
        if watch.purchasePrice != nil, watch.currentEstimatedValue != nil {
            return loc("Unavailable: purchase and value use different currencies")
        }
        return nil
    }

    private var historySection: some View {
        DisclosureGroup("Valuation History", isExpanded: $showsHistory) {
            historyRows.font(.body).padding(.top, Spacing.s)
        }
        .font(.headline)
    }

    private var historyRows: some View {
        let visible = showAllHistory ? history : Array(history.prefix(12))
        return VStack(alignment: .leading, spacing: Spacing.s) {
            if history.isEmpty {
                Text("No valuations recorded. Edit the watch to add an estimated market value.")
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(visible, id: \.id) { point in
                        HStack(alignment: .firstTextBaseline) {
                            Text(point.date.formatted(date: .abbreviated, time: .omitted))
                                .monospacedDigit()
                                .frame(width: 120, alignment: .leading)
                            Text(money(point.value, point.currency)).monospacedDigit().sensitive()
                            Spacer(minLength: Spacing.m)
                            Text(PriceSourceLabel.text(for: point))
                                .font(.callout).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .padding(.vertical, 6)
                        .accessibilityElement(children: .combine)
                        .contentShape(.rect)
                        .contextMenu {
                            if point.source != .purchase {
                                Button("Delete Valuation…", systemImage: "trash", role: .destructive) { pointToDelete = point }
                            }
                        }
                        if point.id != visible.last?.id { Hairline() }
                    }
                }
                if history.count > 12 {
                    Button(showAllHistory ? loc("Show Fewer") : locf("Show All %lld", history.count)) { showAllHistory.toggle() }
                        .buttonStyle(.link)
                }
            }
        }
    }

    private func money(_ value: Decimal, _ currency: String) -> String {
        MoneyFormatter(currencyCode: currency).string(from: value)
    }
}

/// Sheets and dialogs shared by the owned and dream variants of the Value tab.
private struct ValueTabSheets: ViewModifier {
    let watch: Watch
    @Binding var isRecording: Bool
    @Binding var pointToDelete: PricePoint?
    @Binding var errorMessage: String?
    let deletePoint: () -> Void

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isRecording) { RecordValuationSheet(watch: watch) }
            .confirmationDialog(
                loc("Delete this valuation?"),
                isPresented: Binding(get: { pointToDelete != nil }, set: { if !$0 { pointToDelete = nil } }),
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive, action: deletePoint)
            } message: {
                Text("It is removed from the valuation history. The current estimated value is recalculated.")
            }
            .alert("Couldn't Update Valuations", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
    }
}
