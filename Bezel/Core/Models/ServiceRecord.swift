import Foundation
import SwiftData

/// Something done to the watch. Not every record is a full overhaul: see `serviceType`.
@Model
final class ServiceRecord {
    var id: UUID = UUID()
    var date: Date = Date.now
    var serviceProvider: String = ""
    var serviceType: ServiceType = ServiceType.other
    var cost: Decimal?
    var currency: String = "EUR"
    var descriptionText: String = ""
    var partsReplaced: [String] = []
    var movementServiced: Bool = false
    var casePolished: Bool = false
    var braceletPolished: Bool = false
    var waterResistanceTested: Bool = false
    var timingAdjusted: Bool = false
    var warrantyExpiration: Date?
    var notes: String = ""
    var watch: Watch?
    @Relationship(deleteRule: .nullify, inverse: \WatchDocument.serviceRecord)
    var documents: [WatchDocument]?

    init(date: Date, serviceType: ServiceType, serviceProvider: String = "") {
        self.date = date
        self.serviceType = serviceType
        self.serviceProvider = serviceProvider
    }
}
