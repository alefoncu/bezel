import Foundation
import SwiftData

/// The central entity. Every other record hangs off a watch.
///
/// CloudKit-readiness: every attribute has a default or is optional, relationships are optional
/// and there are no unique constraints. `id` is a stable UUID used for routing, windows and backups.
@Model
final class Watch {
    // Identity
    var id: UUID = UUID()
    var brand: String = ""
    var model: String = ""
    var reference: String = ""
    var serialNumber: String?
    var nickname: String?
    var productionYear: Int?

    // Ownership. Purchase *details* (seller, location, fees) live in `PurchaseRecord`.
    var purchaseDate: Date?
    var purchasePrice: Decimal?
    var purchaseCurrency: String = "EUR"
    var ownershipStatus: OwnershipStatus = OwnershipStatus.owned

    // Value. `currentEstimatedValue` caches the latest PricePoint; history lives in `PricePoint`.
    var currentEstimatedValue: Decimal?
    var valuationCurrency: String = "EUR"
    var insuranceValue: Decimal?

    // Technical
    var movementType: MovementType = MovementType.automatic
    var movementName: String?
    /// Millimetres.
    var caseDiameter: Double?
    var caseMaterial: String?
    var dialDescription: String?
    var braceletOrStrap: String?
    /// Metres.
    var waterResistance: Int?
    /// Hours.
    var powerReserve: Int?

    // Set
    var boxStatus: SetItemStatus = SetItemStatus.unknown
    var papersStatus: SetItemStatus = SetItemStatus.unknown
    var warrantyCardStatus: SetItemStatus = SetItemStatus.unknown
    var manualsStatus: SetItemStatus = SetItemStatus.unknown
    var hangTagsStatus: SetItemStatus = SetItemStatus.unknown
    var extraLinksStatus: SetItemStatus = SetItemStatus.unknown
    var accessories: String?

    var condition: WatchCondition = WatchCondition.unknown
    /// Free-form collector notes. Dated notes live in `WatchNote`.
    var notes: String = ""

    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    var archivedAt: Date?

    /// File name resolved by the image-storage service (Phase 3); never raw image bytes.
    var primaryImageFileName: String?

    // Relationships. Everything owned by a watch is deleted with it.
    @Relationship(deleteRule: .cascade, inverse: \PurchaseRecord.watch)
    var purchaseRecord: PurchaseRecord?
    @Relationship(deleteRule: .cascade, inverse: \DreamWatchMetadata.watch)
    var dreamMetadata: DreamWatchMetadata?
    @Relationship(deleteRule: .cascade, inverse: \PricePoint.watch)
    var pricePoints: [PricePoint]?
    @Relationship(deleteRule: .cascade, inverse: \TimingSession.watch)
    var timingSessions: [TimingSession]?
    @Relationship(deleteRule: .cascade, inverse: \TimingMeasurement.watch)
    var timingMeasurements: [TimingMeasurement]?
    @Relationship(deleteRule: .cascade, inverse: \ServiceRecord.watch)
    var serviceRecords: [ServiceRecord]?
    @Relationship(deleteRule: .cascade, inverse: \ServiceTask.watch)
    var serviceTasks: [ServiceTask]?
    @Relationship(deleteRule: .cascade, inverse: \WatchDocument.watch)
    var documents: [WatchDocument]?
    @Relationship(deleteRule: .cascade, inverse: \WearLog.watch)
    var wearLogs: [WearLog]?
    @Relationship(deleteRule: .cascade, inverse: \WatchPhoto.watch)
    var photos: [WatchPhoto]?
    @Relationship(deleteRule: .cascade, inverse: \WatchNote.watch)
    var noteEntries: [WatchNote]?

    init(
        brand: String,
        model: String,
        reference: String = "",
        ownershipStatus: OwnershipStatus = .owned
    ) {
        self.brand = brand
        self.model = model
        self.reference = reference
        self.ownershipStatus = ownershipStatus
    }
}

// MARK: - Non-persisted conveniences

extension Watch {
    var displayName: String {
        [brand, model].filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// "Rolex Submariner Date — 126610LV"
    var windowTitle: String {
        reference.isEmpty ? displayName : "\(displayName) — \(reference)"
    }

    var marketIdentity: WatchIdentity {
        WatchIdentity(brand: brand, model: model, reference: reference, dial: dialDescription)
    }

    var allPricePoints: [PricePoint] { pricePoints ?? [] }
    var allTimingSessions: [TimingSession] { timingSessions ?? [] }
    var allTimingMeasurements: [TimingMeasurement] { timingMeasurements ?? [] }
    var allServiceRecords: [ServiceRecord] { serviceRecords ?? [] }
    var allServiceTasks: [ServiceTask] { serviceTasks ?? [] }
    var allDocuments: [WatchDocument] { documents ?? [] }
    var allWearLogs: [WearLog] { wearLogs ?? [] }

    func touch(now: Date = .now) {
        updatedAt = now
    }
}
