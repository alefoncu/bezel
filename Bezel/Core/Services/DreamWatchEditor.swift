import Foundation
import SwiftData

enum DreamWatchError: LocalizedError {
    case invalidValue
    case invalidTarget

    var errorDescription: String? {
        switch self {
        case .invalidValue: loc("Enter an estimated value greater than zero, or leave it empty.")
        case .invalidTarget: loc("Enter a target price greater than zero, or leave it empty.")
        }
    }
}

struct DreamWatchDraft: Equatable {
    var brand = ""
    var model = ""
    var reference = ""
    var productionYear: Int?
    var currency: String
    var estimatedValue: Decimal?
    var targetPrice: Decimal?
    var priority: DreamPriority = .medium
    var notes = ""
    var alertWhenBelowTarget = false
    var alertOnMaterialChange = false
    /// Percent, e.g. 5 for 5%.
    var materialChangePercent = 5.0

    init(currency: String) { self.currency = currency }

    @MainActor
    init(watch: Watch) {
        self.init(currency: watch.valuationCurrency)
        brand = watch.brand
        model = watch.model
        reference = watch.reference
        productionYear = watch.productionYear
        estimatedValue = watch.currentEstimatedValue
        notes = watch.notes
        if let meta = watch.dreamMetadata {
            targetPrice = meta.targetPrice
            priority = meta.priority
            alertWhenBelowTarget = meta.alertWhenBelowTarget
            alertOnMaterialChange = meta.alertOnMaterialChange
            materialChangePercent = meta.materialChangeThreshold * 100
        }
    }

    var isValid: Bool {
        !brand.trimmed.isEmpty && !model.trimmed.isEmpty
    }

    var wantsAlerts: Bool { alertWhenBelowTarget || alertOnMaterialChange }
}

/// Dream watches are a wish list: no purchase, listing or dealer data. A dream can be promoted to the
/// collection when it is acquired, keeping its price history.
@MainActor
enum DreamWatchEditor {
    @discardableResult
    static func create(_ draft: DreamWatchDraft, in context: ModelContext, now: Date = .now) throws -> Watch {
        try validate(draft)
        let watch = Watch(brand: draft.brand.trimmed, model: draft.model.trimmed, reference: draft.reference.trimmed, ownershipStatus: .dream)
        context.insert(watch)
        watch.createdAt = now
        let metadata = DreamWatchMetadata(dateAdded: now)
        context.insert(metadata)
        metadata.watch = watch
        apply(draft, to: watch, metadata: metadata)
        metadata.valueWhenAdded = draft.estimatedValue
        try context.save()
        if let value = draft.estimatedValue {
            try MarketValueService.recordManual(value: value, date: now, for: watch, in: context, now: now)
        }
        return watch
    }

    /// Returns the watch's value before the edit, so the caller can evaluate price alerts.
    @discardableResult
    static func update(_ watch: Watch, from draft: DreamWatchDraft, in context: ModelContext, now: Date = .now) throws -> Decimal? {
        try validate(draft)
        let previous = watch.currentEstimatedValue
        let previousCurrency = watch.valuationCurrency
        let metadata: DreamWatchMetadata
        if let existing = watch.dreamMetadata {
            metadata = existing
        } else {
            metadata = DreamWatchMetadata(dateAdded: now)
            context.insert(metadata)
            metadata.watch = watch
        }
        watch.brand = draft.brand.trimmed
        watch.model = draft.model.trimmed
        watch.reference = draft.reference.trimmed
        apply(draft, to: watch, metadata: metadata)
        watch.touch(now: now)
        try context.save()

        if let value = draft.estimatedValue, value != previous || previousCurrency != draft.currency {
            try MarketValueService.recordManual(value: value, date: now, for: watch, in: context, now: now)
            if metadata.valueWhenAdded == nil { metadata.valueWhenAdded = value }
            try context.save()
        } else if previousCurrency != draft.currency {
            // Currency changed with no new value: the old number was in the old currency.
            MarketValueService.recomputeCurrentValue(for: watch)
            try context.save()
        }
        // A value in another currency isn't comparable, so it can't raise a price alert.
        return previousCurrency == draft.currency ? previous : nil
    }

    /// The dream has been acquired: it joins the collection (edit it to add purchase details) and keeps
    /// its valuation history. The wish-list data (target, alerts) is dropped.
    static func markAsAcquired(_ watch: Watch, in context: ModelContext, now: Date = .now) throws {
        guard watch.ownershipStatus == .dream else { return }
        if let metadata = watch.dreamMetadata { context.delete(metadata) }
        watch.ownershipStatus = .owned
        watch.purchaseCurrency = watch.valuationCurrency
        watch.touch(now: now)
        try context.save()
    }

    // MARK: Private

    private static func validate(_ draft: DreamWatchDraft) throws {
        if let value = draft.estimatedValue, value <= 0 { throw DreamWatchError.invalidValue }
        if let target = draft.targetPrice, target <= 0 { throw DreamWatchError.invalidTarget }
        guard WatchValidationError.isValidYear(draft.productionYear) else { throw WatchValidationError.invalidYear }
    }

    private static func apply(_ draft: DreamWatchDraft, to watch: Watch, metadata: DreamWatchMetadata) {
        watch.productionYear = draft.productionYear
        watch.valuationCurrency = draft.currency
        watch.purchaseCurrency = draft.currency
        watch.notes = draft.notes
        metadata.currency = draft.currency
        metadata.targetPrice = draft.targetPrice
        metadata.priority = draft.priority
        metadata.alertWhenBelowTarget = draft.alertWhenBelowTarget
        metadata.alertOnMaterialChange = draft.alertOnMaterialChange
        metadata.materialChangeThreshold = max(draft.materialChangePercent, 0.1) / 100
    }
}
