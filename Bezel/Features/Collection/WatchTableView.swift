import SwiftUI

/// Native macOS table: sortable, resizable, column-customisable (hide/show/reorder), keyboard
/// navigable. Column layout persists per scene via `SceneStorage`.
struct WatchTableView: View {
    let watches: [Watch]
    @Bindable var router: AppRouter
    @State private var sortOrder = [KeyPathComparator(\CollectionRow.name)]
    @SceneStorage("collection.tableColumns") private var columns: TableColumnCustomization<CollectionRow>

    private var rows: [CollectionRow] {
        watches.map(CollectionRow.init).sorted(using: sortOrder)
    }

    var body: some View {
        Table(rows, selection: $router.selectedWatchIDs, sortOrder: $sortOrder, columnCustomization: $columns) {
            Group {
                TableColumn("Watch", value: \CollectionRow.name) { row in
                    HStack(spacing: Spacing.s + 2) {
                        WatchThumbnail(watch: row.watch, size: 40)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(row.watch.brand).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            Text(row.watch.model).font(.display(14)).lineLimit(1)
                        }
                    }
                }
                .width(min: 190, ideal: 250)
                .customizationID("watch")

                TableColumn("Brand", value: \CollectionRow.brand)
                    .width(min: 80, ideal: 120)
                    .customizationID("brand")
                    .defaultVisibility(.hidden)

                TableColumn("Model", value: \CollectionRow.model)
                    .width(min: 100, ideal: 160)
                    .customizationID("model")
                    .defaultVisibility(.hidden)

                TableColumn("Reference", value: \CollectionRow.reference) { row in
                    Text(row.reference.isEmpty ? "—" : row.reference)
                        .font(.body.monospaced())
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .width(min: 90, ideal: 170)
                .customizationID("reference")

                TableColumn("Year", value: \CollectionRow.year) { row in
                    Text(row.watch.productionYear.map { String($0) } ?? "—").monospacedDigit()
                }
                .width(min: 50, ideal: 60)
                .customizationID("year")
                .defaultVisibility(.hidden)

                TableColumn("Purchase Price", value: \CollectionRow.purchaseSort) { row in
                    Text(money(row.watch.purchasePrice, row.watch.purchaseCurrency)).monospacedDigit().sensitive()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .width(min: 90, ideal: 110)
                .customizationID("purchasePrice")
                .defaultVisibility(.hidden)

                TableColumn("Current Value", value: \CollectionRow.valueSort) { row in
                    Text(money(row.watch.currentEstimatedValue, row.watch.valuationCurrency)).monospacedDigit().sensitive()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .width(min: 90, ideal: 110)
                .customizationID("currentValue")
            }

            Group {
                TableColumn("Gain/Loss", value: \CollectionRow.gainSort) { row in
                    if let gain = row.watch.gainLoss, let fraction = row.watch.gainFraction {
                        let formatter = MoneyFormatter(currencyCode: row.watch.valuationCurrency)
                        Text("\(formatter.signedString(from: gain))  \(PercentageFormatter.signedString(fromFraction: fraction))")
                            .monospacedDigit()
                            .foregroundStyle(gain >= 0 ? Theme.good : Theme.overdue)
                            .lineLimit(1)
                            .sensitive()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    } else {
                        Text("—").foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                .width(min: 130, ideal: 160)
                .customizationID("gainLoss")

                TableColumn("Accuracy", value: \CollectionRow.rateSort) { row in
                    Text(row.watch.latestTimingRate.map { TimingRateFormatter.string(secondsPerDay: $0) } ?? "—")
                        .monospacedDigit()
                }
                .width(min: 80, ideal: 100)
                .customizationID("accuracy")

                TableColumn("Last Service", value: \CollectionRow.serviceSort) { row in
                    Text(row.watch.lastServiceDate.map { RelativeDateFormatter.string(from: $0) } ?? "—")
                        .lineLimit(1)
                }
                .width(min: 90, ideal: 120)
                .customizationID("lastService")
                .defaultVisibility(.hidden)

                TableColumn("Last Worn", value: \CollectionRow.wornSort) { row in
                    Text(row.watch.lastWornDate.map { RelativeDateFormatter.string(from: $0) } ?? "—")
                        .lineLimit(1)
                }
                .width(min: 90, ideal: 120)
                .customizationID("lastWorn")
            }
        }
        .contextMenu(forSelectionType: UUID.self) { ids in
            WatchContextMenu(ids: ids, router: router)
        } primaryAction: { ids in
            if let id = ids.first { router.open(id) }
        }
        .alternatingRowBackgrounds(.disabled)
        .scrollContentBackground(.hidden)
        .onDeleteCommand(perform: router.selectedWatchIDs.isEmpty ? nil : { router.requestDeleteSelection() })
    }

    private func money(_ value: Decimal?, _ currency: String) -> String {
        value.map { MoneyFormatter(currencyCode: currency).string(from: $0) } ?? "—"
    }
}
