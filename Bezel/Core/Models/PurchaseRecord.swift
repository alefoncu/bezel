import Foundation
import SwiftData

/// Details of how a watch was acquired. Date, price and currency stay on `Watch`
/// (single source of truth); this holds only what the headline fields do not.
@Model
final class PurchaseRecord {
    var id: UUID = UUID()
    var purchaseLocation: String?
    var purchasedFrom: String?
    var conditionAtPurchase: WatchCondition = WatchCondition.unknown
    /// Taxes, import duties, fees: kept separate so the purchase price stays comparable to market value.
    var additionalCosts: Decimal?
    var notes: String = ""
    var watch: Watch?

    init() {}
}
