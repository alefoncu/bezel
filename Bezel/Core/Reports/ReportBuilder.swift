import Foundation

enum ReportKind: String, CaseIterable, Identifiable {
    case collectionSummary, insuranceInventory

    var id: String { rawValue }

    var title: String {
        switch self {
        case .collectionSummary: loc("Collection Summary")
        case .insuranceInventory: loc("Insurance Inventory")
        }
    }

    var summary: String {
        switch self {
        case .collectionSummary: loc("Every watch with its purchase price, estimated value, gain or loss and wear.")
        case .insuranceInventory: loc("Owned watches with identifying details, serial numbers, set contents and insured values.")
        }
    }

    var fileName: String { title }
}

/// Builds CSV reports from the collection. Money is written as plain numbers with a separate currency
/// column, dates as ISO 8601 (yyyy-MM-dd), so the files open cleanly in Numbers or Excel in any language.
@MainActor
enum ReportBuilder {
    static func csv(_ kind: ReportKind, watches: [Watch], now: Date = .now) -> String {
        switch kind {
        case .collectionSummary: collectionSummary(watches, now: now)
        case .insuranceInventory: insuranceInventory(watches)
        }
    }

    private static func sorted(_ watches: [Watch]) -> [Watch] {
        watches.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    private static func collectionSummary(_ watches: [Watch], now: Date) -> String {
        let rows = sorted(watches).filter { $0.ownershipStatus != .dream }.map { watch in
            [
                watch.brand, watch.model, watch.reference, watch.productionYear.map(String.init) ?? "", watch.ownershipStatus.title,
                CSV.date(watch.purchaseDate), CSV.decimal(watch.purchasePrice), watch.purchaseCurrency,
                CSV.decimal(watch.currentEstimatedValue), watch.valuationCurrency,
                CSV.decimal(watch.gainLoss), CSV.number(watch.gainFraction.map { $0 * 100 }, digits: 1),
                watch.movementType.title, CSV.date(watch.lastWornDate),
                String(WearStatistics.daysWornThisYear(watch, now: now)),
            ]
        }
        return CSV.document(
            header: [loc("Brand"), loc("Model"), loc("Reference"), loc("Year"), loc("Status"), loc("Purchase Date"), loc("Purchase Price"), loc("Purchase Currency"),
                     loc("Estimated Value"), loc("Valuation Currency"), loc("Gain/Loss"), loc("Gain/Loss %"), loc("Movement"), loc("Last Worn"), loc("Days Worn This Year")],
            rows: rows
        )
    }

    private static func insuranceInventory(_ watches: [Watch]) -> String {
        let rows = sorted(watches).filter { $0.ownershipStatus == .owned }.map { watch in
            [
                watch.brand, watch.model, watch.reference, watch.serialNumber ?? "", watch.productionYear.map(String.init) ?? "",
                watch.caseMaterial ?? "", watch.caseDiameter.map { CSV.number($0, digits: 1) } ?? "",
                CSV.decimal(watch.insuranceValue), CSV.decimal(watch.currentEstimatedValue), watch.valuationCurrency,
                watch.boxStatus.title, watch.papersStatus.title, watch.warrantyCardStatus.title, watch.condition.title,
            ]
        }
        return CSV.document(
            header: [loc("Brand"), loc("Model"), loc("Reference"), loc("Serial Number"), loc("Year"), loc("Case Material"), loc("Case Diameter (mm)"),
                     loc("Insurance Value"), loc("Estimated Value"), loc("Currency"), loc("Box"), loc("Papers"), loc("Warranty Card"), loc("Condition")],
            rows: rows
        )
    }
}
