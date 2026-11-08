import Foundation
import SwiftData

enum WearError: LocalizedError {
    case futureDate
    case endBeforeStart
    case dreamWatch

    var errorDescription: String? {
        switch self {
        case .futureDate: loc("You can't log a wear for a day that hasn't happened yet.")
        case .endBeforeStart: loc("The end time is before the start time.")
        case .dreamWatch: loc("Dream watches can't be worn. Move it to My Watches first.")
        }
    }
}

/// Wear is tracked by day: one entry per watch per day, with optional start and end times and a note.
@MainActor
enum WearService {
    static func startOfDay(_ date: Date, calendar: Calendar = .current) -> Date {
        calendar.startOfDay(for: date)
    }

    static func log(for watch: Watch, on date: Date, calendar: Calendar = .current) -> WearLog? {
        let day = startOfDay(date, calendar: calendar)
        return watch.allWearLogs.first { calendar.isDate($0.date, inSameDayAs: day) }
    }

    static func isWorn(_ watch: Watch, on date: Date = .now, calendar: Calendar = .current) -> Bool {
        log(for: watch, on: date, calendar: calendar) != nil
    }

    /// Logs a wear, or updates the existing entry for that day: a watch is never counted twice in one day.
    @discardableResult
    static func wear(
        _ watch: Watch,
        on date: Date = .now,
        start: Date? = nil,
        end: Date? = nil,
        notes: String? = nil,
        in context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> WearLog {
        guard watch.ownershipStatus != .dream else { throw WearError.dreamWatch }
        let day = startOfDay(date, calendar: calendar)
        guard day <= startOfDay(now, calendar: calendar) else { throw WearError.futureDate }
        if let start, let end, end < start { throw WearError.endBeforeStart }

        let entry: WearLog
        if let existing = log(for: watch, on: day, calendar: calendar) {
            entry = existing
        } else {
            entry = WearLog(date: day)
            context.insert(entry)
            entry.watch = watch
        }
        if let start { entry.startTime = start }
        if let end { entry.endTime = end }
        if let notes { entry.notes = notes }
        watch.touch(now: now)
        try context.save()
        return entry
    }

    /// The one-click action: marks the watch worn today, or takes it back off if it already is.
    /// Returns whether the watch is worn today afterwards.
    @discardableResult
    static func toggleToday(_ watch: Watch, in context: ModelContext, now: Date = .now, calendar: Calendar = .current) throws -> Bool {
        if let existing = log(for: watch, on: now, calendar: calendar) {
            try remove(existing, in: context)
            return false
        }
        try wear(watch, on: now, in: context, now: now, calendar: calendar)
        return true
    }

    static func remove(_ log: WearLog, in context: ModelContext) throws {
        log.watch?.touch()
        context.delete(log)
        try context.save()
    }
}
