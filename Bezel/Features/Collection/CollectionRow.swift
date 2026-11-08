import Foundation

/// Flat, sortable snapshot of a watch for the table. Sort keys are non-optional; the optional
/// fields drive display so a missing value shows "—" rather than a fake zero.
struct CollectionRow: Identifiable, Hashable {
    let id: UUID
    let watch: Watch

    let name: String
    let brand: String
    let model: String
    let reference: String
    let year: Int
    let purchaseSort: Decimal
    let valueSort: Decimal
    let gainSort: Double
    let rateSort: Double
    let serviceSort: Date
    let wornSort: Date

    init(_ watch: Watch) {
        self.watch = watch
        id = watch.id
        name = watch.displayName
        brand = watch.brand
        model = watch.model
        reference = watch.reference
        year = watch.productionYear ?? 0
        purchaseSort = watch.purchasePrice ?? 0
        valueSort = watch.currentEstimatedValue ?? 0
        gainSort = watch.gainFraction ?? -.infinity
        rateSort = watch.latestTimingRate.map(abs) ?? .infinity
        serviceSort = watch.lastServiceDate ?? .distantPast
        wornSort = watch.lastWornDate ?? .distantPast
    }

    static func == (lhs: CollectionRow, rhs: CollectionRow) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
