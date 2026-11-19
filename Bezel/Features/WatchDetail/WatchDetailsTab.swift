import SwiftUI

/// The watch's full passport: identity, technical, ownership and set. Gaps show as "—" so they are easy to spot.
struct WatchDetailsTab: View {
    let watch: Watch

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxl) {
            DetailSection(title: loc("Identity"), rows: [
                (loc("Brand"), watch.brand),
                (loc("Model"), watch.model),
                (loc("Reference"), watch.reference),
                (loc("Serial Number"), watch.serialNumber),
                (loc("Nickname"), watch.nickname),
                (loc("Production Year"), watch.productionYear.map { String($0) }),
            ])

            DetailSection(title: loc("Technical"), rows: [
                (loc("Movement"), watch.movementName),
                (loc("Movement Type"), watch.movementType.title),
                (loc("Case Diameter"), watch.caseDiameter.map { "\($0.formatted(.number.precision(.fractionLength(0...1)))) mm" }),
                (loc("Case Material"), watch.caseMaterial),
                (loc("Dial"), watch.dialDescription),
                (loc("Bracelet or Strap"), watch.braceletOrStrap),
                (loc("Water Resistance"), watch.waterResistance.map { "\($0) m" }),
                (loc("Power Reserve"), watch.powerReserve.map { "\($0) h" }),
            ])

            if watch.ownershipStatus != .dream {
                DetailSection(title: loc("Ownership"), rows: [
                    ("Purchase Date", watch.purchaseDate?.formatted(date: .abbreviated, time: .omitted)),
                    (loc("Purchase Price"), watch.purchasePrice.map { MoneyFormatter(currencyCode: watch.purchaseCurrency).string(from: $0) }),
                    (loc("Purchased From"), watch.purchaseRecord?.purchasedFrom),
                    (loc("Purchase Location"), watch.purchaseRecord?.purchaseLocation),
                    ("Condition at Purchase", watch.purchaseRecord.map { $0.conditionAtPurchase.title }),
                    ("Condition", watch.condition.title),
                ], sensitiveLabels: [loc("Purchase Price")])

                DetailSection(title: loc("Set"), rows: [
                    (loc("Box"), watch.boxStatus.title),
                    (loc("Papers"), watch.papersStatus.title),
                    (loc("Warranty Card"), watch.warrantyCardStatus.title),
                    (loc("Manuals"), watch.manualsStatus.title),
                    (loc("Hang Tags"), watch.hangTagsStatus.title),
                    (loc("Extra Links"), watch.extraLinksStatus.title),
                    (loc("Accessories"), watch.accessories),
                ])
            }
        }
    }
}
