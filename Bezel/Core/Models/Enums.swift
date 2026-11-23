import Foundation

/// Enums persisted by SwiftData. Raw values are stable storage keys: never rename a case
/// without a migration. `title` is derived from the raw value for display.
protocol TitledEnum: RawRepresentable where RawValue == String {
    var title: String { get }
}

extension TitledEnum {
    var title: String { loc(rawValue.titleCasedFromCamelCase) }
}

/// Sold watches are kept only as personal history; the app has no selling functionality.
enum OwnershipStatus: String, Codable, CaseIterable, Sendable, TitledEnum {
    case owned, dream, sold, archived
}

enum MovementType: String, Codable, CaseIterable, Sendable, TitledEnum {
    case automatic, manual, quartz, springDrive, other
}

/// Used for box, papers, warranty card, manuals, hang tags and extra links.
enum SetItemStatus: String, Codable, CaseIterable, Sendable, TitledEnum {
    case original, replacement, missing, unknown
}

enum WatchCondition: String, Codable, CaseIterable, Sendable, TitledEnum {
    case unworn, excellent, good, fair, poor, unknown
}

enum PriceSource: String, Codable, CaseIterable, Sendable, TitledEnum {
    case purchase, manual, mock, provider, listingMarket, chrono24
}

enum DocumentType: String, Codable, CaseIterable, Sendable, TitledEnum {
    case purchaseInvoice, warrantyCard, serviceInvoice, serviceReport
    case insuranceValuation, certificate, ownershipDocument, photograph, other
}

enum ServiceType: String, Codable, CaseIterable, Sendable, TitledEnum {
    case fullService, movementService, regulation, waterResistanceTest
    case batteryReplacement, polishing, braceletService, repair, inspection, other
}

enum ServiceTaskKind: String, Codable, CaseIterable, Sendable, TitledEnum {
    case fullService, waterResistanceTest, warrantyExpiration, custom
}

enum TimingPosition: String, Codable, CaseIterable, Sendable, TitledEnum {
    case onWrist, dialUp, dialDown, crownUp, crownDown, crownLeft, crownRight, unknown
}

enum WearState: String, Codable, CaseIterable, Sendable, TitledEnum {
    case wornNormally, resting, overnight, unknown
}

enum TimingSessionStatus: String, Codable, CaseIterable, Sendable, TitledEnum {
    case active, completed, cancelled
}

enum TimingConfidence: String, Codable, CaseIterable, Sendable, TitledEnum {
    case low, medium, high
}

/// Direction of the rate across session history, computed by the TimingEngine.
/// `speedingUp` means the rate rose (more seconds gained per day); `slowingDown` means it fell.
enum TimingTrend: String, Codable, CaseIterable, Sendable, TitledEnum {
    case stable, speedingUp, slowingDown, unknown
}

enum DreamPriority: String, Codable, CaseIterable, Sendable, TitledEnum {
    case low, medium, high
}

/// How reliable a market estimate is. Estimates are never presented as transaction prices.
enum MarketConfidence: String, Codable, CaseIterable, Sendable, TitledEnum {
    case low, medium, high
}
