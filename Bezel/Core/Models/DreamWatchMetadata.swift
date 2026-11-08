import Foundation
import SwiftData

/// Extra data for a watch with `ownershipStatus == .dream`. Identity, image and price history
/// are the watch's own; there is no purchase, listing or dealer information here.
@Model
final class DreamWatchMetadata {
    var id: UUID = UUID()
    var dateAdded: Date = Date.now
    var valueWhenAdded: Decimal?
    var targetPrice: Decimal?
    var currency: String = "EUR"
    var priority: DreamPriority = DreamPriority.medium
    var alertWhenBelowTarget: Bool = false
    var alertOnMaterialChange: Bool = false
    /// Fraction, e.g. 0.05 for 5%.
    var materialChangeThreshold: Double = 0.05
    var watch: Watch?

    init(dateAdded: Date = .now) {
        self.dateAdded = dateAdded
    }
}
