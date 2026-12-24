import SwiftUI

/// The last six months as a grid of days: which ones you wore a watch, at a glance.
struct WearCalendar: View {
    /// Names of the watches worn, by start of day.
    let days: [Date: [String]]
    var weeks = 26
    var now: Date = .now

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        VStack(alignment: .leading, spacing: Spacing.s) {
            HStack(alignment: .top, spacing: 4) {
                ForEach(0..<weeks, id: \.self) { column in
                    let start = calendar.date(byAdding: .weekOfYear, value: column - weeks + 1, to: thisWeek) ?? thisWeek
                    VStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { offset in
                            let day = calendar.date(byAdding: .day, value: offset, to: start) ?? start
                            cell(day, today: today)
                        }
                    }
                }
            }
            HStack(spacing: Spacing.s) {
                Text("Last six months").foregroundStyle(.secondary)
                Spacer()
                Text(plural(recentCount, "%lld day", "%lld days")).monospacedDigit().foregroundStyle(.secondary)
            }
            .font(.caption)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Wear calendar")
        .accessibilityValue(plural(recentCount, "%lld day", "%lld days"))
    }

    private var recentCount: Int {
        let cutoff = Calendar.current.date(byAdding: .weekOfYear, value: -weeks, to: now) ?? now
        return days.keys.count { $0 >= cutoff }
    }

    private func cell(_ day: Date, today: Date) -> some View {
        let worn = days[day] ?? []
        let isFuture = day > today
        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(isFuture ? Color.clear : worn.isEmpty ? Theme.surfaceRaised : Theme.accent.opacity(worn.count > 1 ? 1 : 0.75))
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 18)
            .overlay {
                if day == today { RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(Color.primary.opacity(0.6)) }
            }
            .help(isFuture ? "" : "\(day.formatted(date: .abbreviated, time: .omitted))\(worn.isEmpty ? "" : " · " + worn.joined(separator: ", "))")
    }

    /// Groups every wear log of these watches by day.
    @MainActor
    static func days(for watches: [Watch], calendar: Calendar = .current) -> [Date: [String]] {
        var result: [Date: [String]] = [:]
        for watch in watches {
            for log in watch.allWearLogs { result[calendar.startOfDay(for: log.date), default: []].append(watch.displayName) }
        }
        return result
    }
}
