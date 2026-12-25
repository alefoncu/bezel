import SwiftData
import SwiftUI

/// Up to five watches side by side. Rows where they differ stand out; the columns keep the
/// collection's order.
struct CompareWatchesSheet: View {
    static let limit = 5

    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)]) private var watches: [Watch]
    @Environment(\.dismiss) private var dismiss
    @State private var selection: Set<UUID>
    @State private var onlyDifferences = false

    init(preselected: Set<UUID> = []) {
        // A set has no order: take a repeatable five, and the grid orders them as the collection does.
        _selection = State(initialValue: Set(preselected.sorted { $0.uuidString < $1.uuidString }.prefix(Self.limit)))
    }

    private var owned: [Watch] { watches.filter { $0.ownershipStatus == .owned } }
    private var chosen: [Watch] { watches.filter { selection.contains($0.id) } }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            HStack(spacing: Spacing.m) {
                Text("Compare Watches").font(.display(22)).accessibilityAddTraits(.isHeader)
                Spacer()
                Toggle("Only differences", isOn: $onlyDifferences)
                    .toggleStyle(.checkbox)
                    .disabled(chosen.count < 2)
                Menu("Choose Watches", systemImage: "checklist") {
                    ForEach(owned, id: \.id) { watch in
                        Toggle(watch.displayName, isOn: binding(for: watch))
                            .disabled(!selection.contains(watch.id) && selection.count >= Self.limit)
                    }
                }
                .fixedSize()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            if chosen.count < 2 {
                ContentUnavailableView("Choose Watches to Compare", systemImage: "rectangle.split.3x1",
                                       description: Text("Pick between two and five watches from the menu above."))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView([.horizontal, .vertical]) { grid }
            }
            Text("Up to five watches. Values are in each watch's own currency.")
                .font(.system(size: 11.5)).foregroundStyle(Theme.ink3)
        }
        .padding(Theme.margin)
        .frame(minWidth: 780, idealWidth: 860, minHeight: 600, idealHeight: 700)
        .background(Theme.canvas)
    }

    private func binding(for watch: Watch) -> Binding<Bool> {
        Binding(
            get: { selection.contains(watch.id) },
            set: { on in
                if on { if selection.count < Self.limit { selection.insert(watch.id) } }
                else { selection.remove(watch.id) }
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
            (loc("Gain/Loss"), { $0.gainFraction.map { PercentageFormatter.signedString(fromFraction: $0) } ?? "—" }, false),
            (loc("Latest Rate"), { $0.latestTimingRate.map { TimingRateFormatter.string(secondsPerDay: $0) } ?? "—" }, false),
            (loc("Days Worn"), { "\(Set($0.allWearLogs.map { Calendar.current.startOfDay(for: $0.date) }).count)" }, false),
        ]
    }

    private var grid: some View {
        let chosen = chosen
        let compared = rows.map { row in (row: row, differs: Set(chosen.map(row.value)).count > 1) }
        let visible = compared.filter { !onlyDifferences || $0.differs }
        return Grid(alignment: .leading, horizontalSpacing: Spacing.xl, verticalSpacing: Spacing.m) {
            GridRow {
                Color.clear.frame(width: 120, height: 1)
                ForEach(chosen, id: \.id) { watch in
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        WatchImageView(watch: watch, maxPixelSize: 400)
                            .frame(width: 140, height: 175)
                            .clipShape(.rect(cornerRadius: Theme.plateRadius))
                        Eyebrow(watch.brand)
                        Text(watch.model).font(.display(15)).lineLimit(2, reservesSpace: true)
                    }
                    .frame(width: 140, alignment: .leading)
                }
            }
            ForEach(Array(visible.enumerated()), id: \.offset) { _, item in
                Hairline().gridCellUnsizedAxes(.horizontal)
                GridRow {
                    Text(item.row.label).font(.system(size: 12)).foregroundStyle(Theme.ink2)
                    ForEach(chosen, id: \.id) { watch in
                        SwiftUI.Group {
                            if item.row.sensitive { Text(item.row.value(watch)).sensitive() } else { Text(item.row.value(watch)) }
                        }
                        .font(.system(size: 13, weight: item.differs ? .semibold : .regular).monospacedDigit())
                        .foregroundStyle(item.differs ? Theme.ink : Theme.ink3)
                        .frame(width: 140, alignment: .leading)
                    }
                }
            }
        }
        .padding(.bottom, Spacing.l)
    }
}
