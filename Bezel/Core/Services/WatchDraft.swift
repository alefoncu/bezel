import Foundation

/// Editable copy of a watch's fields, used by the Add/Edit form. Only brand and model are required.
struct WatchDraft: Equatable {
    // Basic
    var brand = ""
    var model = ""
    var reference = ""
    var productionYear: Int?

    // Ownership
    var currency: String
    var hasPurchaseDate = false
    var purchaseDate = Date.now
    var purchasePrice: Decimal?
    var purchasedFrom = ""
    var purchaseLocation = ""
    var conditionAtPurchase: WatchCondition = .unknown

    // Set
    var boxStatus: SetItemStatus = .unknown
    var papersStatus: SetItemStatus = .unknown
    var warrantyCardStatus: SetItemStatus = .unknown
    var manualsStatus: SetItemStatus = .unknown
    var hangTagsStatus: SetItemStatus = .unknown
    var extraLinksStatus: SetItemStatus = .unknown
    var accessories = ""

    // Technical
    var movementType: MovementType = .automatic
    var movementName = ""
    var caseDiameter: Double?
    var caseMaterial = ""
    var dialDescription = ""
    var braceletOrStrap = ""
    var waterResistance: Int?
    var powerReserve: Int?

    // Optional
    var serialNumber = ""
    var nickname = ""
    var condition: WatchCondition = .unknown
    var currentEstimatedValue: Decimal?
    var insuranceValue: Decimal?
    var notes = ""

    init(currency: String) {
        self.currency = currency
    }

    var isValid: Bool {
        !brand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

extension WatchDraft {
    init(watch: Watch) {
        self.init(currency: watch.purchaseCurrency)
        brand = watch.brand
        model = watch.model
        reference = watch.reference
        productionYear = watch.productionYear
        if let date = watch.purchaseDate {
            hasPurchaseDate = true
            purchaseDate = date
        }
        purchasePrice = watch.purchasePrice
        purchasedFrom = watch.purchaseRecord?.purchasedFrom ?? ""
        purchaseLocation = watch.purchaseRecord?.purchaseLocation ?? ""
        conditionAtPurchase = watch.purchaseRecord?.conditionAtPurchase ?? .unknown
        boxStatus = watch.boxStatus
        papersStatus = watch.papersStatus
        warrantyCardStatus = watch.warrantyCardStatus
        manualsStatus = watch.manualsStatus
        hangTagsStatus = watch.hangTagsStatus
        extraLinksStatus = watch.extraLinksStatus
        accessories = watch.accessories ?? ""
        movementType = watch.movementType
        movementName = watch.movementName ?? ""
        caseDiameter = watch.caseDiameter
        caseMaterial = watch.caseMaterial ?? ""
        dialDescription = watch.dialDescription ?? ""
        braceletOrStrap = watch.braceletOrStrap ?? ""
        waterResistance = watch.waterResistance
        powerReserve = watch.powerReserve
        serialNumber = watch.serialNumber ?? ""
        nickname = watch.nickname ?? ""
        condition = watch.condition
        currentEstimatedValue = watch.currentEstimatedValue
        insuranceValue = watch.insuranceValue
        notes = watch.notes
    }
}

enum WatchValidationError: LocalizedError, Equatable {
    case missingName
    case negativeAmount(String)
    case nonPositiveValue
    case invalidYear
    case invalidSize(String)
    case futurePurchaseDate

    var errorDescription: String? {
        switch self {
        case .missingName: loc("Enter a brand and a model.")
        case .negativeAmount(let field): String(format: loc("%@: it can't be negative."), field)
        case .nonPositiveValue: loc("The estimated market value must be greater than zero, or left empty.")
        case .invalidYear: loc("Enter a production year between 1800 and next year, or leave it empty.")
        case .invalidSize(let field): String(format: loc("%@: it must be a sensible positive number."), field)
        case .futurePurchaseDate: loc("The purchase date can't be in the future.")
        }
    }

    static func isValidYear(_ year: Int?, now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard let year else { return true }
        return (1800...(calendar.component(.year, from: now) + 1)).contains(year)
    }
}

extension WatchDraft {
    /// Throws the first problem found. Nothing is saved when this throws.
    func validate(now: Date = .now) throws {
        guard isValid else { throw WatchValidationError.missingName }
        if let price = purchasePrice, price < 0 { throw WatchValidationError.negativeAmount(loc("The purchase price")) }
        if let insurance = insuranceValue, insurance < 0 { throw WatchValidationError.negativeAmount(loc("The insurance value")) }
        if let value = currentEstimatedValue, value <= 0 { throw WatchValidationError.nonPositiveValue }
        guard WatchValidationError.isValidYear(productionYear, now: now) else { throw WatchValidationError.invalidYear }
        if let diameter = caseDiameter, !(diameter > 0 && diameter.isFinite) { throw WatchValidationError.invalidSize(loc("The case diameter")) }
        if let resistance = waterResistance, resistance < 0 { throw WatchValidationError.negativeAmount(loc("The water resistance")) }
        if let reserve = powerReserve, reserve < 0 { throw WatchValidationError.negativeAmount(loc("The power reserve")) }
        if hasPurchaseDate, purchaseDate > now.addingTimeInterval(86_400) { throw WatchValidationError.futurePurchaseDate }
    }
}
