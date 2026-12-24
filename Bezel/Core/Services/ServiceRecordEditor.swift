import Foundation
import SwiftData

enum ServiceRecordError: LocalizedError {
    case futureDate
    case negativeCost

    var errorDescription: String? {
        switch self {
        case .futureDate: loc("A service record is for work already done. To plan future work, add a reminder instead.")
        case .negativeCost: loc("The cost can't be negative.")
        }
    }
}

struct ServiceRecordDraft: Equatable {
    var date = Date.now
    var serviceType: ServiceType = .inspection
    var serviceProvider = ""
    var cost: Decimal?
    var currency: String
    var descriptionText = ""
    /// One part per line (commas also separate).
    var partsText = ""
    var movementServiced = false
    var casePolished = false
    var braceletPolished = false
    var waterResistanceTested = false
    var timingAdjusted = false
    var hasWarranty = false
    var warrantyExpiration = Date.now
    var notes = ""

    init(currency: String) { self.currency = currency }

    /// A new record for `watch`. When a reminder is due soon, it starts as that kind of work, so saving
    /// also completes the reminder that brought you here.
    @MainActor
    init(for watch: Watch, now: Date = .now) {
        self.init(currency: watch.valuationCurrency)
        let horizon = Calendar.current.date(byAdding: .day, value: MaintenanceOverview.upcomingHorizonDays, to: now) ?? now
        guard let task = watch.nextDueTask, let due = task.dueDate, due <= horizon else { return }
        if task.kind == .fullService { serviceType = .fullService }
        if task.kind == .waterResistanceTest { serviceType = .waterResistanceTest }
    }

    init(record: ServiceRecord) {
        self.init(currency: record.currency)
        date = record.date
        serviceType = record.serviceType
        serviceProvider = record.serviceProvider
        cost = record.cost
        descriptionText = record.descriptionText
        partsText = record.partsReplaced.joined(separator: "\n")
        movementServiced = record.movementServiced
        casePolished = record.casePolished
        braceletPolished = record.braceletPolished
        waterResistanceTested = record.waterResistanceTested
        timingAdjusted = record.timingAdjusted
        if let warranty = record.warrantyExpiration {
            hasWarranty = true
            warrantyExpiration = warranty
        }
        notes = record.notes
    }

    var parts: [String] {
        partsText.split(whereSeparator: { $0 == "\n" || $0 == "," }).map { String($0).trimmed }.filter { !$0.isEmpty }
    }

    /// Kinds of reminder this record satisfies. A full service doesn't automatically mean the water
    /// resistance was tested; that needs its own tick.
    var completesReminderKinds: Set<ServiceTaskKind> {
        var kinds: Set<ServiceTaskKind> = []
        if serviceType == .fullService { kinds.insert(.fullService) }
        if serviceType == .waterResistanceTest || waterResistanceTested { kinds.insert(.waterResistanceTest) }
        return kinds
    }
}

@MainActor
enum ServiceRecordEditor {
    @discardableResult
    static func save(
        _ draft: ServiceRecordDraft,
        for watch: Watch,
        existing: ServiceRecord? = nil,
        in context: ModelContext,
        now: Date = .now
    ) throws -> ServiceRecord {
        guard draft.date <= Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now else { throw ServiceRecordError.futureDate }
        if let cost = draft.cost, cost < 0 { throw ServiceRecordError.negativeCost }

        let record: ServiceRecord
        if let existing {
            record = existing
        } else {
            record = ServiceRecord(date: draft.date, serviceType: draft.serviceType)
            context.insert(record)
            record.watch = watch
        }
        record.date = draft.date
        record.serviceType = draft.serviceType
        record.serviceProvider = draft.serviceProvider.trimmed
        record.cost = draft.cost
        record.currency = draft.currency
        record.descriptionText = draft.descriptionText.trimmed
        record.partsReplaced = draft.parts
        record.movementServiced = draft.movementServiced
        record.casePolished = draft.casePolished
        record.braceletPolished = draft.braceletPolished
        record.waterResistanceTested = draft.waterResistanceTested
        record.timingAdjusted = draft.timingAdjusted
        record.warrantyExpiration = draft.hasWarranty ? draft.warrantyExpiration : nil
        record.notes = draft.notes
        watch.touch(now: now)
        try context.save()
        return record
    }

    /// Open reminders this draft would satisfy.
    static func matchingOpenReminders(for draft: ServiceRecordDraft, on watch: Watch) -> [ServiceTask] {
        let kinds = draft.completesReminderKinds
        return watch.allServiceTasks.filter { !$0.isCompleted && kinds.contains($0.kind) }
    }

    static func delete(_ record: ServiceRecord, in context: ModelContext) throws {
        record.watch?.touch()
        context.delete(record)
        try context.save()
    }
}
