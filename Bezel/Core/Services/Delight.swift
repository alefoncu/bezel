import Foundation

/// A short line for the top of Overview: it follows the time of day and what is on the wrist.
enum DailyGreeting {
    @MainActor
    static func message(for watches: [Watch], now: Date = .now, calendar: Calendar = .current) -> String {
        let owned = watches.filter { $0.ownershipStatus == .owned }
        if let worn = owned.first(where: { WearService.isWorn($0, on: now, calendar: calendar) }) {
            return String(format: loc("Today on your wrist: %@."), worn.displayName)
        }
        let options: [String]
        switch DayPhase(date: now, calendar: calendar) {
        case .dawn:
            options = [loc("Good morning. Which watch sets the tone today?"),
                       loc("A new day. The wrist is still free."),
                       loc("Early start. Pick something worth the sunrise.")]
        case .day:
            options = [loc("Nothing on the wrist yet today."),
                       loc("It's not too late to choose a watch for today."),
                       loc("Your collection is waiting for the afternoon.")]
        case .dusk:
            options = [loc("Evening. A good time for something dressier."),
                       loc("Golden hour calls for a watch with a bit of shine."),
                       loc("The day isn't over. Log a watch for tonight.")]
        case .night:
            options = [loc("Quiet night. Rest your watches, or log today's."),
                       loc("Late already. Did you wear one today?"),
                       loc("Winding down. Time to put the day on record.")]
        }
        let day = calendar.ordinality(of: .day, in: .year, for: now) ?? 0
        return options[day % options.count]
    }
}

/// Chooses a watch to wear: the ones left alone longest are the most likely.
enum SurprisePicker {
    /// Weight grows with days since last worn (never worn counts as a year), plus one so nothing is impossible.
    static func weight(for lastWorn: Date?, now: Date, calendar: Calendar = .current) -> Double {
        guard let lastWorn else { return 366 }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: lastWorn), to: calendar.startOfDay(for: now)).day ?? 0
        return Double(min(max(days, 0), 365)) + 1
    }

    @MainActor
    static func pick(
        from watches: [Watch],
        excluding excluded: Set<UUID> = [],
        now: Date = .now,
        calendar: Calendar = .current,
        using generator: inout some RandomNumberGenerator
    ) -> Watch? {
        var candidates = watches.filter { $0.ownershipStatus == .owned && !excluded.contains($0.id) }
        // Prefer watches not already worn today; fall back to everything if all have been.
        let free = candidates.filter { !WearService.isWorn($0, on: now, calendar: calendar) }
        if !free.isEmpty { candidates = free }
        guard !candidates.isEmpty else { return nil }

        let weights = candidates.map { weight(for: $0.allWearLogs.map(\.date).max(), now: now, calendar: calendar) }
        var roll = Double.random(in: 0..<weights.reduce(0, +), using: &generator)
        for (watch, weight) in zip(candidates, weights) {
            roll -= weight
            if roll < 0 { return watch }
        }
        return candidates.last
    }
}
