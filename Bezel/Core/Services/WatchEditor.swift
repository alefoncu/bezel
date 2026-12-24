import Foundation
import SwiftData

/// All create / edit / archive / delete rules for watches, kept out of the views.
///
/// Valuation policy: a market value is an estimate. Entering a new or changed value appends a
/// manual `PricePoint`; history is never rewritten. Clearing the field does not erase a stored
/// value or its history. The purchase price is the one exception: it is a fact the user may
/// correct, so the single `.purchase` point follows it.
@MainActor
enum WatchEditor {
    @discardableResult
    static func create(from draft: WatchDraft, in context: ModelContext, now: Date = .now) throws -> Watch {
        try draft.validate(now: now)
        let watch = Watch(brand: "", model: "")
        context.insert(watch)
        watch.createdAt = now
        apply(draft, to: watch, in: context, now: now)
        try context.save()
        return watch
    }

    static func update(_ watch: Watch, from draft: WatchDraft, in context: ModelContext, now: Date = .now) throws {
        try draft.validate(now: now)
        apply(draft, to: watch, in: context, now: now)
        try context.save()
    }

    /// Archives or restores owned watches. Dream watches are never touched (a wish isn't archived, and
    /// "restoring" one would wrongly turn it into an owned watch); repeating the same action changes nothing.
    /// Sold watches leave the collection but keep their history. Restoring from Sold brings one back.
    static func markSold(_ watches: [Watch], in context: ModelContext, now: Date = .now) throws {
        for watch in watches where watch.ownershipStatus == .owned || watch.ownershipStatus == .archived {
            watch.ownershipStatus = .sold
            watch.archivedAt = watch.archivedAt ?? now
            watch.touch(now: now)
        }
        try context.save()
    }

    static func setArchived(_ archived: Bool, for watches: [Watch], in context: ModelContext, now: Date = .now) throws {
        for watch in watches where watch.ownershipStatus != .dream {
            if archived {
                guard watch.ownershipStatus == .owned else { continue }
                watch.ownershipStatus = .archived
                watch.archivedAt = now
            } else {
                guard watch.ownershipStatus != .owned else { continue }
                watch.ownershipStatus = .owned
                watch.archivedAt = nil
            }
            watch.touch(now: now)
        }
        try context.save()
    }

    /// Deletes watches with everything attached to them, including their photo and document files.
    static func delete(
        _ watches: [Watch],
        in context: ModelContext,
        imageStorage: (any ImageStorage)? = nil,
        documentStorage: (any DocumentStorage)? = nil
    ) throws {
        var imageFiles: [String] = []
        var documentFiles: [String] = []
        for watch in watches {
            if let primary = watch.primaryImageFileName { imageFiles.append(primary) }
            imageFiles += (watch.photos ?? []).map(\.fileName)
            documentFiles += watch.allDocuments.compactMap(\.storedFileName)
        }
        for watch in watches { context.delete(watch) }
        try context.save()
        // Files go only after the records are safely gone.
        for file in imageFiles { imageStorage?.delete(fileName: file) }
        for file in documentFiles { try? documentStorage?.delete(fileName: file) }
    }

    // MARK: - Applying a draft

    private static func apply(_ draft: WatchDraft, to watch: Watch, in context: ModelContext, now: Date) {
        let previousValue = watch.currentEstimatedValue
        let previousCurrency = watch.valuationCurrency

        watch.brand = draft.brand.trimmed
        watch.model = draft.model.trimmed
        watch.reference = draft.reference.trimmed
        watch.productionYear = draft.productionYear

        watch.purchaseDate = draft.hasPurchaseDate ? draft.purchaseDate : nil
        watch.purchasePrice = draft.purchasePrice
        watch.purchaseCurrency = draft.currency
        watch.valuationCurrency = draft.currency
        watch.insuranceValue = draft.insuranceValue

        watch.boxStatus = draft.boxStatus
        watch.papersStatus = draft.papersStatus
        watch.warrantyCardStatus = draft.warrantyCardStatus
        watch.manualsStatus = draft.manualsStatus
        watch.hangTagsStatus = draft.hangTagsStatus
        watch.extraLinksStatus = draft.extraLinksStatus
        watch.accessories = draft.accessories.nilIfBlank

        watch.movementType = draft.movementType
        watch.movementName = draft.movementName.nilIfBlank
        watch.caseDiameter = draft.caseDiameter
        watch.caseMaterial = draft.caseMaterial.nilIfBlank
        watch.dialDescription = draft.dialDescription.nilIfBlank
        watch.braceletOrStrap = draft.braceletOrStrap.nilIfBlank
        watch.waterResistance = draft.waterResistance
        watch.powerReserve = draft.powerReserve

        watch.serialNumber = draft.serialNumber.nilIfBlank
        watch.nickname = draft.nickname.nilIfBlank
        watch.condition = draft.condition
        watch.notes = draft.notes

        syncPurchaseRecord(draft, for: watch, in: context)
        syncPurchasePoint(for: watch, in: context, now: now)
        recordValuation(draft.currentEstimatedValue, previousValue: previousValue,
                        previousCurrency: previousCurrency, for: watch, in: context, now: now)
        if previousCurrency != draft.currency {
            // The old number was in another currency. Keep only what the history says in the new one.
            MarketValueService.recomputeCurrentValue(for: watch)
        }
        watch.touch(now: now)
    }

    private static func syncPurchaseRecord(_ draft: WatchDraft, for watch: Watch, in context: ModelContext) {
        let hasContent = !draft.purchasedFrom.trimmed.isEmpty
            || !draft.purchaseLocation.trimmed.isEmpty
            || draft.conditionAtPurchase != .unknown
        guard hasContent || watch.purchaseRecord != nil else { return }

        let record: PurchaseRecord
        if let existing = watch.purchaseRecord {
            record = existing
        } else {
            record = PurchaseRecord()
            context.insert(record)
            record.watch = watch
        }
        record.purchasedFrom = draft.purchasedFrom.nilIfBlank
        record.purchaseLocation = draft.purchaseLocation.nilIfBlank
        record.conditionAtPurchase = draft.conditionAtPurchase
    }

    private static func syncPurchasePoint(for watch: Watch, in context: ModelContext, now: Date) {
        let existing = watch.allPricePoints.first { $0.source == .purchase }
        guard let price = watch.purchasePrice else {
            if let existing { context.delete(existing) }
            return
        }
        let date = watch.purchaseDate ?? existing?.date ?? now
        if let existing {
            existing.value = price
            existing.currency = watch.purchaseCurrency
            existing.date = date
        } else {
            let point = PricePoint(date: date, value: price, currency: watch.purchaseCurrency,
                                   source: .purchase, sourceDescription: loc("Purchase price"), isManual: true)
            context.insert(point)
            point.watch = watch
        }
    }

    private static func recordValuation(
        _ value: Decimal?,
        previousValue: Decimal?,
        previousCurrency: String,
        for watch: Watch,
        in context: ModelContext,
        now: Date
    ) {
        guard let value, value > 0 else { return }
        guard value != previousValue || watch.valuationCurrency != previousCurrency else { return }
        // Validated above, and `now` is never in the future of itself, so this cannot throw.
        _ = try? MarketValueService.recordManual(value: value, date: now, for: watch, in: context, now: now)
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilIfBlank: String? { trimmed.isEmpty ? nil : trimmed }
}
