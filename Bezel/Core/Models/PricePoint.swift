import Foundation
import SwiftData

/// One valuation in a watch's history. New valuations append; history is never overwritten.
/// A value is an *estimate* unless `source == .purchase`.
@Model
final class PricePoint {
    var id: UUID = UUID()
    var date: Date = Date.now
    var value: Decimal = 0
    var currency: String = "EUR"
    var source: PriceSource = PriceSource.manual
    var sourceDescription: String = ""
    var isManual: Bool = true
    /// When the entry was made; breaks ties between valuations dated the same day.
    var createdAt: Date = Date.now
    var watch: Watch?

    init(
        date: Date,
        value: Decimal,
        currency: String,
        source: PriceSource,
        sourceDescription: String = "",
        isManual: Bool
    ) {
        self.date = date
        self.value = value
        self.currency = currency
        self.source = source
        self.sourceDescription = sourceDescription
        self.isManual = isManual
    }
}
