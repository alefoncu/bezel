import Foundation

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
