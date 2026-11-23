import SwiftData
import SwiftUI

/// Up to five watches side by side.
struct CompareWatchesSheet: View {
    static let limit = 5

    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)]) private var watches: [Watch]
    @Environment(\.dismiss) private var dismiss
    @State private var selection: [UUID]
    @AppStorage(SettingsKey.preferredCurrency) private var currency = CurrencyPreference.defaultCode

    init(preselected: Set<UUID> = []) {
        _selection = State(initialValue: Array(preselected.prefix(Self.limit)))
    }

    private var owned: [Watch] { watches.filter { $0.ownershipStatus == .owned } }
    private var chosen: [Watch] { selection.compactMap { id in watches.first { $0.id == id } } }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            HStack {
                Text("Compare Watches").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                Spacer()
                Menu("Choose Watches", systemImage: "checklist") {
                    ForEach(owned, id: \.id) { watch in
                        Toggle(watch.displayName, isOn: binding(for: watch))
                            .disabled(!selection.contains(watch.id) && selection.count >= Self.limit)
                    }
                }
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            if chosen.count < 2 {
                ContentUnavailableView("Choose Watches to Compare", systemImage: "rectangle.split.3x1",
                                       description: Text("Pick between two and five watches from the menu above."))
            } else {
                ScrollView([.horizontal, .vertical]) { grid }
            }
            Text("Up to five watches. Values are in each watch's own currency.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(Spacing.xl)
        .frame(minWidth: 780, minHeight: 560)
    }

    private func binding(for watch: Watch) -> Binding<Bool> {
        Binding(
            get: { selection.contains(watch.id) },
            set: { on in
                if on { if selection.count < Self.limit { selection.append(watch.id) } }
                else { selection.removeAll { $0 == watch.id } }
            }
        )
    }

    // MARK: - Grid

    private var rows: [(label: String, value: (Watch) -> String, sensitive: Bool)] {
        [
            (loc("Reference"), { $0.reference.isEmpty ? "—" : $0.reference }, false),
            (loc("Year"), { $0.productionYear.map(String.init) ?? "—" }, false),
            (loc("Movement"), { $0.movementName ?? $0.movementType.title }, false),
            (loc("Case"), { $0.caseDiameter.map { "\($0.formatted(.number.precision(.fractionLength(0...1)))) mm" } ?? "—" }, false),
            (loc("Water Resistance"), { $0.waterResistance.map { "\($0) m" } ?? "—" }, false),
            (loc("Power Reserve"), { $0.powerReserve.map { "\($0) h" } ?? "—" }, false),
            (loc("Purchase Price"), { watch in watch.purchasePrice.map { MoneyFormatter(currencyCode: watch.purchaseCurrency).string(from: $0) } ?? "—" }, true),
            (loc("Estimated Value"), { watch in watch.currentEstimatedValue.map { MoneyFormatter(currencyCode: watch.valuationCurrency).string(from: $0) } ?? "—" }, true),
            (loc("Gain/Loss"), { $0.gainFraction.map { PercentageFormatter.signedString(fromFraction: $0) } ?? "—" }, true),
            (loc("Latest Rate"), { $0.latestTimingRate.map { TimingRateFormatter.string(secondsPerDay: $0) } ?? "—" }, false),
            (loc("Days Worn"), { "\(Set($0.allWearLogs.map { Calendar.current.startOfDay(for: $0.date) }).count)" }, false),
        ]
    }

    private var grid: some View {
        Grid(alignment: .leading, horizontalSpacing: Spacing.xl, verticalSpacing: Spacing.m) {
            GridRow {
                Color.clear.frame(width: 120, height: 1)
                ForEach(chosen, id: \.id) { watch in
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        WatchImageView(fileName: watch.primaryImageFileName, maxPixelSize: 360, identity: watch.marketIdentity)
                            .frame(width: 140, height: 140)
                            .clipShape(.rect(cornerRadius: 12))
                        Text(watch.brand.uppercased()).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        Text(watch.model).font(.headline).lineLimit(2, reservesSpace: true)
                    }
                    .frame(width: 140, alignment: .leading)
                }
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                Divider().gridCellUnsizedAxes(.horizontal)
                GridRow {
                    Text(row.label).font(.callout).foregroundStyle(.secondary)
                    ForEach(chosen, id: \.id) { watch in
                        Group {
                            if row.sensitive { Text(row.value(watch)).sensitive() } else { Text(row.value(watch)) }
                        }
                        .font(.body.monospacedDigit())
                        .frame(width: 140, alignment: .leading)
                    }
                }
            }
        }
        .padding(.bottom, Spacing.l)
    }
}
