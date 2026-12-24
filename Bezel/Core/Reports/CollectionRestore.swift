import Foundation
import SwiftData

enum RestoreError: LocalizedError {
    case notABackup
    case newerFormat(Int)
    case unreadable(String)

    var errorDescription: String? {
        switch self {
        case .notABackup: loc("This file isn't a Bezel backup.")
        case .newerFormat(let version): "This backup was made by a newer version of the app (format \(version)). Update the app to restore it."
        case .unreadable(let detail): "The backup couldn't be read: \(detail)"
        }
    }
}

struct RestoreSummary: Equatable {
    var restored = 0
    /// Watches skipped because a watch with the same identity is already in the collection.
    var skipped = 0
    var photoFileNames: [String] = []
    var documentFileNames: [String] = []
}

/// Restores a `CollectionBackup` into the store. Restoring *adds*: a watch that is already present (same id)
/// is left untouched, so restoring over an existing collection can never overwrite or duplicate anything.
@MainActor
enum CollectionRestore {
    static func load(_ data: Data) throws -> CollectionBackup {
        let backup: CollectionBackup
        do { backup = try CollectionBackup.decode(data) }
        catch let DecodingError.keyNotFound(key, _) where key.stringValue == "app" || key.stringValue == "formatVersion" { throw RestoreError.notABackup }
        catch let DecodingError.typeMismatch(_, context) { throw RestoreError.unreadable(context.debugDescription) }
        catch let DecodingError.dataCorrupted(context) { throw RestoreError.unreadable(context.debugDescription) }
        catch { throw RestoreError.unreadable(error.localizedDescription) }
        guard ["Bezel", "Chronocomparador"].contains(backup.app) else { throw RestoreError.notABackup }
        guard backup.formatVersion <= CollectionBackup.currentVersion else { throw RestoreError.newerFormat(backup.formatVersion) }
        return backup
    }

    @discardableResult
    static func restore(_ backup: CollectionBackup, into context: ModelContext) throws -> RestoreSummary {
        let existing = Set(try context.fetch(FetchDescriptor<Watch>()).map(\.id))
        var summary = RestoreSummary()
        do {
            for item in backup.watches {
                if existing.contains(item.id) { summary.skipped += 1; continue }
                insert(item, into: context, summary: &summary)
                summary.restored += 1
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        return summary
    }

    private static func insert(_ b: CollectionBackup.WatchBackup, into context: ModelContext, summary: inout RestoreSummary) {
        let w = Watch(brand: b.brand, model: b.model, reference: b.reference, ownershipStatus: b.ownershipStatus)
        context.insert(w)
        w.id = b.id
        w.serialNumber = b.serialNumber; w.nickname = b.nickname; w.productionYear = b.productionYear
        w.purchaseDate = b.purchaseDate; w.purchasePrice = b.purchasePrice; w.purchaseCurrency = b.purchaseCurrency
        w.currentEstimatedValue = b.currentEstimatedValue; w.valuationCurrency = b.valuationCurrency
        w.insuranceValue = b.insuranceValue
        w.movementType = b.movementType; w.movementName = b.movementName; w.caseDiameter = b.caseDiameter
        w.caseMaterial = b.caseMaterial; w.dialDescription = b.dialDescription; w.braceletOrStrap = b.braceletOrStrap
        w.waterResistance = b.waterResistance; w.powerReserve = b.powerReserve
        w.boxStatus = b.boxStatus; w.papersStatus = b.papersStatus; w.warrantyCardStatus = b.warrantyCardStatus
        w.manualsStatus = b.manualsStatus; w.hangTagsStatus = b.hangTagsStatus; w.extraLinksStatus = b.extraLinksStatus
        w.accessories = b.accessories; w.condition = b.condition; w.notes = b.notes
        w.createdAt = b.createdAt; w.updatedAt = b.updatedAt; w.archivedAt = b.archivedAt
        w.primaryImageFileName = b.primaryImageFileName

        if let p = b.purchaseRecord {
            let record = PurchaseRecord()
            context.insert(record)
            record.purchaseLocation = p.purchaseLocation; record.purchasedFrom = p.purchasedFrom
            record.conditionAtPurchase = p.conditionAtPurchase; record.additionalCosts = p.additionalCosts; record.notes = p.notes
            record.watch = w
        }
        if let d = b.dream {
            let meta = DreamWatchMetadata(dateAdded: d.dateAdded)
            context.insert(meta)
            meta.valueWhenAdded = d.valueWhenAdded; meta.targetPrice = d.targetPrice; meta.currency = d.currency
            meta.priority = d.priority; meta.alertWhenBelowTarget = d.alertWhenBelowTarget
            meta.alertOnMaterialChange = d.alertOnMaterialChange; meta.materialChangeThreshold = d.materialChangeThreshold
            meta.watch = w
        }
        for p in b.pricePoints {
            let point = PricePoint(date: p.date, value: p.value, currency: p.currency, source: p.source,
                                   sourceDescription: p.sourceDescription, isManual: p.isManual)
            context.insert(point)
            point.id = p.id; point.createdAt = p.createdAt ?? p.date
            point.watch = w
        }
        var sessions: [TimingSession] = []
        for s in b.timingSessions {
            let session = TimingSession(startDate: s.startDate, status: s.status)
            context.insert(session)
            session.id = s.id; session.endDate = s.endDate; session.notes = s.notes
            session.watch = w
            for m in s.measurements {
                let measurement = TimingMeasurement(referenceTimestamp: m.referenceTimestamp, watchOffsetSeconds: m.watchOffsetSeconds,
                                                    position: m.position, wearState: m.wearState)
                context.insert(measurement)
                measurement.id = m.id; measurement.notes = m.notes
                measurement.watch = w; measurement.session = session
            }
            sessions.append(session)
        }
        // Rate, spread and trend are a cache the backup doesn't carry. Oldest first: a trend reads earlier rates.
        for session in sessions.sorted(by: { $0.startDate < $1.startDate }) { TimingService.recalculate(session) }
        var recordsByID: [UUID: ServiceRecord] = [:]
        for r in b.serviceRecords {
            let record = ServiceRecord(date: r.date, serviceType: r.serviceType, serviceProvider: r.serviceProvider)
            context.insert(record)
            record.id = r.id; record.cost = r.cost; record.currency = r.currency; record.descriptionText = r.descriptionText
            record.partsReplaced = r.partsReplaced; record.movementServiced = r.movementServiced
            record.casePolished = r.casePolished; record.braceletPolished = r.braceletPolished
            record.waterResistanceTested = r.waterResistanceTested; record.timingAdjusted = r.timingAdjusted
            record.warrantyExpiration = r.warrantyExpiration; record.notes = r.notes
            record.watch = w
            recordsByID[r.id] = record
        }
        for t in b.serviceTasks {
            let task = ServiceTask(kind: t.kind, title: t.title, dueDate: t.dueDate)
            context.insert(task)
            task.id = t.id; task.repeatIntervalMonths = t.repeatIntervalMonths
            task.isCompleted = t.isCompleted; task.completedAt = t.completedAt; task.notes = t.notes
            task.watch = w
        }
        for d in b.documents {
            let document = WatchDocument(name: d.name, type: d.type, date: d.date)
            context.insert(document)
            document.id = d.id; document.notes = d.notes
            document.storedFileName = d.storedFileName; document.originalFileName = d.originalFileName
            document.watch = w
            if let id = d.serviceRecordID { document.serviceRecord = recordsByID[id] }
            if let name = d.storedFileName { summary.documentFileNames.append(name) }
        }
        for l in b.wearLogs {
            let log = WearLog(date: l.date)
            context.insert(log)
            log.id = l.id; log.startTime = l.startTime; log.endTime = l.endTime; log.notes = l.notes
            log.watch = w
        }
        for p in b.photos {
            let photo = WatchPhoto(fileName: p.fileName, sortOrder: p.sortOrder)
            context.insert(photo)
            photo.id = p.id; photo.caption = p.caption
            photo.watch = w
            summary.photoFileNames.append(p.fileName)
        }
        for n in b.noteEntries {
            let note = WatchNote(body: n.body, createdAt: n.createdAt)
            context.insert(note)
            note.id = n.id
            note.watch = w
        }
    }
}
