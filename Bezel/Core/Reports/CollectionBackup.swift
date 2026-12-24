import Foundation

/// A complete, readable copy of the collection as JSON. It keeps every relationship (a record sits
/// inside its watch), records the format version, and can carry the photo and document files themselves.
struct CollectionBackup: Codable {
    static let currentVersion = 2

    var formatVersion: Int
    var exportedAt: Date
    var app: String
    var watches: [WatchBackup]
    /// Added in format 2; absent in older files, which restore without photos or documents.
    var files: BackupFiles? = nil

    struct WatchBackup: Codable {
        var id: UUID
        var brand: String, model: String, reference: String
        var serialNumber: String?, nickname: String?
        var productionYear: Int?
        var ownershipStatus: OwnershipStatus
        var purchaseDate: Date?
        var purchasePrice: Decimal?
        var purchaseCurrency: String
        var currentEstimatedValue: Decimal?
        var valuationCurrency: String
        var insuranceValue: Decimal?
        var movementType: MovementType
        var movementName: String?
        var caseDiameter: Double?
        var caseMaterial: String?, dialDescription: String?, braceletOrStrap: String?
        var waterResistance: Int?, powerReserve: Int?
        var boxStatus: SetItemStatus, papersStatus: SetItemStatus, warrantyCardStatus: SetItemStatus
        var manualsStatus: SetItemStatus, hangTagsStatus: SetItemStatus, extraLinksStatus: SetItemStatus
        var accessories: String?
        var condition: WatchCondition
        var notes: String
        var createdAt: Date, updatedAt: Date
        var archivedAt: Date?
        var primaryImageFileName: String?
        var purchaseRecord: PurchaseBackup?
        var dream: DreamBackup?
        var pricePoints: [PricePointBackup]
        var timingSessions: [TimingSessionBackup]
        var serviceRecords: [ServiceRecordBackup]
        var serviceTasks: [ServiceTaskBackup]
        var documents: [DocumentBackup]
        var wearLogs: [WearBackup]
        var photos: [PhotoBackup]
        var noteEntries: [NoteBackup]
    }

    struct PurchaseBackup: Codable {
        var purchaseLocation: String?, purchasedFrom: String?
        var conditionAtPurchase: WatchCondition
        var additionalCosts: Decimal?
        var notes: String
    }

    struct DreamBackup: Codable {
        var dateAdded: Date
        var valueWhenAdded: Decimal?, targetPrice: Decimal?
        var currency: String
        var priority: DreamPriority
        var alertWhenBelowTarget: Bool, alertOnMaterialChange: Bool
        var materialChangeThreshold: Double
    }

    struct PricePointBackup: Codable {
        var id: UUID
        var date: Date
        var value: Decimal
        var currency: String
        var source: PriceSource
        var sourceDescription: String
        var isManual: Bool
        /// Absent in files written before restore existed.
        var createdAt: Date?
    }

    struct MeasurementBackup: Codable {
        var id: UUID
        var referenceTimestamp: Date
        var watchOffsetSeconds: Double
        var position: TimingPosition
        var wearState: WearState
        var notes: String
    }

    struct TimingSessionBackup: Codable {
        var id: UUID
        var startDate: Date
        var endDate: Date?
        var status: TimingSessionStatus
        var notes: String
        var measurements: [MeasurementBackup]
    }

    struct ServiceRecordBackup: Codable {
        var id: UUID
        var date: Date
        var serviceProvider: String
        var serviceType: ServiceType
        var cost: Decimal?
        var currency: String
        var descriptionText: String
        var partsReplaced: [String]
        var movementServiced: Bool, casePolished: Bool, braceletPolished: Bool
        var waterResistanceTested: Bool, timingAdjusted: Bool
        var warrantyExpiration: Date?
        var notes: String
    }

    struct ServiceTaskBackup: Codable {
        var id: UUID
        var kind: ServiceTaskKind
        var title: String
        var dueDate: Date?
        var repeatIntervalMonths: Int?
        var isCompleted: Bool
        var completedAt: Date?
        var notes: String
    }

    struct DocumentBackup: Codable {
        var id: UUID
        var name: String
        var type: DocumentType
        var date: Date
        var notes: String
        var storedFileName: String?, originalFileName: String?
        var serviceRecordID: UUID?
    }

    struct WearBackup: Codable {
        var id: UUID
        var date: Date
        var startTime: Date?, endTime: Date?
        var notes: String
    }

    struct PhotoBackup: Codable {
        var id: UUID
        var fileName: String
        var caption: String
        var sortOrder: Int
    }

    struct NoteBackup: Codable {
        var id: UUID
        var body: String
        var createdAt: Date
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    static func decode(_ data: Data) throws -> CollectionBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(CollectionBackup.self, from: data)
    }

    @MainActor
    static func make(from watches: [Watch], now: Date = .now) -> CollectionBackup {
        CollectionBackup(
            formatVersion: currentVersion, exportedAt: now, app: "Bezel",
            watches: watches.sorted { $0.displayName < $1.displayName }.map(WatchBackup.init(_:))
        )
    }
}

extension CollectionBackup.WatchBackup {
    @MainActor
    init(_ w: Watch) {
        id = w.id; brand = w.brand; model = w.model; reference = w.reference
        serialNumber = w.serialNumber; nickname = w.nickname; productionYear = w.productionYear
        ownershipStatus = w.ownershipStatus; purchaseDate = w.purchaseDate; purchasePrice = w.purchasePrice
        purchaseCurrency = w.purchaseCurrency; currentEstimatedValue = w.currentEstimatedValue
        valuationCurrency = w.valuationCurrency; insuranceValue = w.insuranceValue
        movementType = w.movementType; movementName = w.movementName; caseDiameter = w.caseDiameter
        caseMaterial = w.caseMaterial; dialDescription = w.dialDescription; braceletOrStrap = w.braceletOrStrap
        waterResistance = w.waterResistance; powerReserve = w.powerReserve
        boxStatus = w.boxStatus; papersStatus = w.papersStatus; warrantyCardStatus = w.warrantyCardStatus
        manualsStatus = w.manualsStatus; hangTagsStatus = w.hangTagsStatus; extraLinksStatus = w.extraLinksStatus
        accessories = w.accessories; condition = w.condition; notes = w.notes
        createdAt = w.createdAt; updatedAt = w.updatedAt; archivedAt = w.archivedAt
        primaryImageFileName = w.primaryImageFileName

        purchaseRecord = w.purchaseRecord.map {
            CollectionBackup.PurchaseBackup(purchaseLocation: $0.purchaseLocation, purchasedFrom: $0.purchasedFrom,
                                            conditionAtPurchase: $0.conditionAtPurchase, additionalCosts: $0.additionalCosts, notes: $0.notes)
        }
        dream = w.dreamMetadata.map {
            CollectionBackup.DreamBackup(dateAdded: $0.dateAdded, valueWhenAdded: $0.valueWhenAdded, targetPrice: $0.targetPrice,
                                         currency: $0.currency, priority: $0.priority, alertWhenBelowTarget: $0.alertWhenBelowTarget,
                                         alertOnMaterialChange: $0.alertOnMaterialChange, materialChangeThreshold: $0.materialChangeThreshold)
        }
        pricePoints = w.allPricePoints.sorted { $0.date < $1.date }.map {
            CollectionBackup.PricePointBackup(id: $0.id, date: $0.date, value: $0.value, currency: $0.currency, source: $0.source,
                                              sourceDescription: $0.sourceDescription, isManual: $0.isManual, createdAt: $0.createdAt)
        }
        timingSessions = w.allTimingSessions.sorted { $0.startDate < $1.startDate }.map { session in
            CollectionBackup.TimingSessionBackup(
                id: session.id, startDate: session.startDate, endDate: session.endDate, status: session.status, notes: session.notes,
                measurements: session.allMeasurements.sorted { $0.referenceTimestamp < $1.referenceTimestamp }.map {
                    CollectionBackup.MeasurementBackup(id: $0.id, referenceTimestamp: $0.referenceTimestamp,
                                                       watchOffsetSeconds: $0.watchOffsetSeconds, position: $0.position,
                                                       wearState: $0.wearState, notes: $0.notes)
                })
        }
        serviceRecords = w.allServiceRecords.sorted { $0.date < $1.date }.map {
            CollectionBackup.ServiceRecordBackup(
                id: $0.id, date: $0.date, serviceProvider: $0.serviceProvider, serviceType: $0.serviceType, cost: $0.cost,
                currency: $0.currency, descriptionText: $0.descriptionText, partsReplaced: $0.partsReplaced,
                movementServiced: $0.movementServiced, casePolished: $0.casePolished, braceletPolished: $0.braceletPolished,
                waterResistanceTested: $0.waterResistanceTested, timingAdjusted: $0.timingAdjusted,
                warrantyExpiration: $0.warrantyExpiration, notes: $0.notes)
        }
        serviceTasks = w.allServiceTasks.sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }.map {
            CollectionBackup.ServiceTaskBackup(id: $0.id, kind: $0.kind, title: $0.title, dueDate: $0.dueDate,
                                               repeatIntervalMonths: $0.repeatIntervalMonths, isCompleted: $0.isCompleted,
                                               completedAt: $0.completedAt, notes: $0.notes)
        }
        documents = w.allDocuments.sorted { $0.date < $1.date }.map {
            CollectionBackup.DocumentBackup(id: $0.id, name: $0.name, type: $0.type, date: $0.date, notes: $0.notes,
                                            storedFileName: $0.storedFileName, originalFileName: $0.originalFileName,
                                            serviceRecordID: $0.serviceRecord?.id)
        }
        wearLogs = w.allWearLogs.sorted { $0.date < $1.date }.map {
            CollectionBackup.WearBackup(id: $0.id, date: $0.date, startTime: $0.startTime, endTime: $0.endTime, notes: $0.notes)
        }
        photos = (w.photos ?? []).sorted { $0.sortOrder < $1.sortOrder }.map {
            CollectionBackup.PhotoBackup(id: $0.id, fileName: $0.fileName, caption: $0.caption, sortOrder: $0.sortOrder)
        }
        noteEntries = (w.noteEntries ?? []).sorted { $0.createdAt < $1.createdAt }.map {
            CollectionBackup.NoteBackup(id: $0.id, body: $0.body, createdAt: $0.createdAt)
        }
    }
}
