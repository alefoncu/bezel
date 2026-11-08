import Foundation

enum ReportKind: String, CaseIterable, Identifiable {
    case collectionSummary, insuranceInventory, maintenance, timing, documentsInventory, ownershipHistory

    var id: String { rawValue }

    var title: String {
        switch self {
        case .collectionSummary: loc("Collection Summary")
        case .insuranceInventory: loc("Insurance Inventory")
        case .maintenance: loc("Maintenance Report")
        case .timing: loc("Timing Report")
        case .documentsInventory: loc("Documents Inventory")
        case .ownershipHistory: loc("Ownership History")
        }
    }

    var summary: String {
        switch self {
        case .collectionSummary: loc("Every watch with its purchase price, estimated value, gain or loss and wear.")
        case .insuranceInventory: loc("Owned watches with identifying details, serial numbers, set contents and insured values.")
        case .maintenance: loc("Last service, next planned check, water resistance check and status for each watch.")
        case .timing: loc("Latest measured rate, confidence and session counts for each watch.")
        case .documentsInventory: loc("Every archived document with its type, watch, date and whether the file is present.")
        case .ownershipHistory: loc("When each watch was acquired, from whom, at what price, and whether it left the collection.")
        }
    }

    var fileName: String {
        switch self {
        case .collectionSummary: "Collection Summary"
        case .insuranceInventory: "Insurance Inventory"
        case .maintenance: "Maintenance Report"
        case .timing: "Timing Report"
        case .documentsInventory: "Documents Inventory"
        case .ownershipHistory: "Ownership History"
        }
    }
}

/// Builds CSV reports from the collection. Money is written as plain numbers with a separate currency
/// column, dates as ISO 8601 (yyyy-MM-dd), so the files open cleanly in Numbers or Excel in any language.
@MainActor
enum ReportBuilder {
    static func csv(_ kind: ReportKind, watches: [Watch], documentStorage: (any DocumentStorage)? = nil, now: Date = .now) -> String {
        switch kind {
        case .collectionSummary: collectionSummary(watches, now: now)
        case .insuranceInventory: insuranceInventory(watches)
        case .maintenance: maintenance(watches, now: now)
        case .timing: timing(watches, now: now)
        case .documentsInventory: documentsInventory(watches, storage: documentStorage)
        case .ownershipHistory: ownershipHistory(watches)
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
            header: ["Brand", "Model", "Reference", "Year", "Status", "Purchase Date", "Purchase Price", "Purchase Currency",
                     "Estimated Value", "Valuation Currency", "Gain/Loss", "Gain/Loss %", "Movement", "Last Worn", "Days Worn This Year"],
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
            header: ["Brand", "Model", "Reference", "Serial Number", "Year", "Case Material", "Case Diameter (mm)",
                     "Insurance Value", "Estimated Value", "Currency", "Box", "Papers", "Warranty Card", "Condition"],
            rows: rows
        )
    }

    private static func maintenance(_ watches: [Watch], now: Date) -> String {
        let rows = sorted(watches).filter { $0.ownershipStatus == .owned }.map { watch in
            let summary = MaintenanceOverview.summary(for: watch, now: now)
            return [
                watch.displayName, watch.reference, CSV.date(summary.lastService), CSV.date(summary.nextCheckDate),
                summary.nextCheckTitle ?? "", CSV.date(summary.waterResistanceCheck),
                summary.timingHealth.title, summary.status.title, String(watch.allServiceRecords.count),
                CSV.decimal(watch.allServiceRecords.compactMap(\.cost).reduce(0, +)),
            ]
        }
        return CSV.document(
            header: ["Watch", "Reference", "Last Service", "Next Planned Check", "Next Check Title", "Water Resistance Check",
                     "Timing Status", "Status", "Service Records", "Total Service Cost"],
            rows: rows
        )
    }

    private static func timing(_ watches: [Watch], now: Date) -> String {
        let rows = sorted(watches).filter { $0.ownershipStatus == .owned }.map { watch in
            let sessions = watch.allTimingSessions.filter { $0.status != .cancelled }
            let latest = sessions.filter { $0.calculatedRateSecondsPerDay != nil }.max { $0.startDate < $1.startDate }
            return [
                watch.displayName, watch.reference,
                CSV.number(latest?.calculatedRateSecondsPerDay, digits: 1), latest.map { $0.confidenceLevel.title } ?? "",
                CSV.number(latest?.standardDeviation, digits: 2), CSV.date(latest?.startDate),
                String(sessions.count), String(sessions.reduce(0) { $0 + $1.allMeasurements.count }),
                WatchHealthService.assess(watch, now: now).status.title,
            ]
        }
        return CSV.document(
            header: ["Watch", "Reference", "Latest Rate (s/day)", "Confidence", "Spread (s)", "Latest Session",
                     "Sessions", "Measurements", "Timing Health"],
            rows: rows
        )
    }

    private static func documentsInventory(_ watches: [Watch], storage: (any DocumentStorage)?) -> String {
        let documents = watches.flatMap { watch in watch.allDocuments.map { (watch, $0) } }
            .sorted { $0.1.date != $1.1.date ? $0.1.date > $1.1.date : $0.1.name < $1.1.name }
        let rows = documents.map { watch, document -> [String] in
            let present: String = {
                guard let storage else { return "" }
                return DocumentService.availability(of: document, storage: storage) == .available ? "Yes" : "No"
            }()
            let size = document.storedFileName.flatMap { storage?.byteCount(of: $0) }
            return [document.name, document.type.title, watch.displayName, CSV.date(document.date),
                    document.originalFileName ?? "", present, size.map(String.init) ?? "", document.notes]
        }
        return CSV.document(
            header: ["Name", "Type", "Watch", "Date", "Original File", "File Present", "Size (bytes)", "Notes"],
            rows: rows
        )
    }

    private static func ownershipHistory(_ watches: [Watch]) -> String {
        let rows = sorted(watches).filter { $0.ownershipStatus != .dream }.map { watch in
            [
                watch.displayName, watch.reference, watch.ownershipStatus.title, CSV.date(watch.purchaseDate),
                watch.purchaseRecord?.purchasedFrom ?? "", watch.purchaseRecord?.purchaseLocation ?? "",
                CSV.decimal(watch.purchasePrice), watch.purchaseCurrency,
                watch.purchaseRecord?.conditionAtPurchase.title ?? "", CSV.date(watch.createdAt), CSV.date(watch.archivedAt),
            ]
        }
        return CSV.document(
            header: ["Watch", "Reference", "Status", "Purchase Date", "Purchased From", "Purchase Location", "Purchase Price",
                     "Currency", "Condition at Purchase", "Added to App", "Archived or Sold"],
            rows: rows
        )
    }
}
