import SwiftUI

/// Days as a grid of weeks, with months, weekdays and a legend: which ones you wore a watch.
/// Shows a full year where it fits and six months otherwise.
struct WearCalendar: View {
    /// Names of the watches worn, by start of day.
    let days: [Date: [String]]
    var now: Date = .now

    private let cellSize: CGFloat = 12
    private let gap: CGFloat = 3

    var body: some View {
        ViewThatFits(in: .horizontal) {
            calendarGrid(weeks: 53)
            calendarGrid(weeks: 26)
            calendarGrid(weeks: 13)
        }
    }

    private func calendarGrid(weeks: Int) -> some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let starts = (0..<weeks).map { calendar.date(byAdding: .weekOfYear, value: $0 - weeks + 1, to: thisWeek) ?? thisWeek }
        let worn = days.keys.count { $0 >= (starts.first ?? today) && $0 <= today }
        return VStack(alignment: .leading, spacing: Spacing.s) {
            HStack(alignment: .top, spacing: gap) {
                weekdayLabels(firstDay: thisWeek)
                ForEach(Array(starts.enumerated()), id: \.offset) { index, start in
                    VStack(spacing: gap) {
                        Color.clear.frame(width: cellSize, height: 14)
                            .overlay(alignment: .leading) {
                                if let month = monthLabel(index, starts) {
                                    Text(month).font(.system(size: 10.5)).foregroundStyle(Theme.ink3).fixedSize()
                                }
                            }
                        ForEach(0..<7, id: \.self) { offset in
                            cell(calendar.date(byAdding: .day, value: offset, to: start) ?? start, today: today)
                        }
                    }
                }
            }
            HStack(spacing: Spacing.m) {
                Text(plural(worn, "%lld day", "%lld days")).monospacedDigit()
                Spacer(minLength: Spacing.l)
                legend(Theme.surfaceRaised, loc("Not worn"))
                legend(Theme.accent.opacity(0.65), loc("One watch"))
                legend(Theme.accent, loc("Several"))
            }
            .font(.system(size: 11.5))
            .foregroundStyle(Theme.ink2)
            .frame(width: CGFloat(weeks) * (cellSize + gap) + 22)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Wear calendar")
        .accessibilityValue(monthlySummary(since: starts.first ?? today))
    }

    private func weekdayLabels(firstDay: Date) -> some View {
        let calendar = Calendar.current
        return VStack(spacing: gap) {
            Color.clear.frame(width: 22, height: 14)
            ForEach(0..<7, id: \.self) { offset in
                let day = calendar.date(byAdding: .day, value: offset, to: firstDay) ?? firstDay
                Text(offset.isMultiple(of: 2) ? day.formatted(.dateTime.weekday(.narrow)) : "")
                    .font(.system(size: 9.5)).foregroundStyle(Theme.ink3)
                    .frame(width: 22, height: cellSize, alignment: .leading)
            }
        }
    }

    /// The month's name over the first week that starts in it.
    private func monthLabel(_ index: Int, _ starts: [Date]) -> String? {
        let calendar = Calendar.current
        let month = calendar.component(.month, from: starts[index])
        if index > 0, calendar.component(.month, from: starts[index - 1]) == month { return nil }
        // A sliver of a month at the left edge would collide with the next name.
        if index == 0, starts.count > 2, calendar.component(.month, from: starts[2]) != month { return nil }
        return starts[index].formatted(.dateTime.month(.abbreviated))
    }

    private func legend(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: cellSize, height: cellSize)
            Text(title)
        }
    }

    private func monthlySummary(since start: Date) -> String {
        let calendar = Calendar.current
        let months = Dictionary(grouping: days.keys.filter { $0 >= start && $0 <= now }) {
            calendar.dateInterval(of: .month, for: $0)?.start ?? $0
        }
        return months.keys.sorted().map {
            "\($0.formatted(.dateTime.month(.wide))): \(plural(months[$0]?.count ?? 0, "%lld day", "%lld days"))"
        }.joined(separator: ", ")
    }

    private func cell(_ day: Date, today: Date) -> some View {
        let worn = days[day] ?? []
        let isFuture = day > today
        return RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(isFuture ? Color.clear : worn.isEmpty ? Theme.surfaceRaised : Theme.accent.opacity(worn.count > 1 ? 1 : 0.65))
            .frame(width: cellSize, height: cellSize)
            .overlay {
                if day == today { RoundedRectangle(cornerRadius: 2, style: .continuous).strokeBorder(Theme.ink) }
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
