import SwiftUI
import WidgetKit

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry { SnapshotEntry(date: .now, snapshot: .placeholder) }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: .now, snapshot: context.isPreview ? .placeholder : (WidgetSnapshot.read() ?? .placeholder)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let entry = SnapshotEntry(date: .now, snapshot: WidgetSnapshot.read() ?? .placeholder)
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(30 * 60))))
    }
}

// MARK: - Collection

struct CollectionWidgetView: View {
    let entry: SnapshotEntry

    var body: some View {
        let s = entry.snapshot
        VStack(alignment: .leading, spacing: 4) {
            Label("Collection", systemImage: "watch.analog").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if s.valuesHidden {
                Text("Values hidden").font(.headline).foregroundStyle(.secondary)
            } else if let value = s.valueText {
                Text(value).font(.title2.weight(.semibold).monospacedDigit()).minimumScaleFactor(0.6).lineLimit(1)
            } else {
                Text("No value yet").font(.headline).foregroundStyle(.secondary)
            }
            Text(s.watchCount == 1 ? "1 watch" : "\(s.watchCount) watches").font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CollectionWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BezelCollection", provider: SnapshotProvider()) { entry in
            CollectionWidgetView(entry: entry).containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Collection")
        .description("How many watches you own and what they're worth.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Today

struct TodayWidgetView: View {
    let entry: SnapshotEntry

    var body: some View {
        let s = entry.snapshot
        VStack(alignment: .leading, spacing: 4) {
            Label("Today", systemImage: "checkmark.circle").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if let worn = s.wornTodayName {
                Text(worn).font(.headline).lineLimit(2)
                Text("on your wrist").font(.caption).foregroundStyle(.secondary)
            } else if let suggestion = s.suggestionName {
                Text("Nothing logged yet").font(.caption).foregroundStyle(.secondary)
                Text(suggestion).font(.headline).lineLimit(2)
                Text("suggested").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("No watches yet").font(.headline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BezelToday", provider: SnapshotProvider()) { entry in
            TodayWidgetView(entry: entry).containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Today's Watch")
        .description("The watch you're wearing today, or a suggestion.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Next service

struct ServiceWidgetView: View {
    let entry: SnapshotEntry

    var body: some View {
        let s = entry.snapshot
        VStack(alignment: .leading, spacing: 4) {
            Label("Next Service", systemImage: "wrench.and.screwdriver").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if let title = s.nextReminderTitle, let date = s.nextReminderDate {
                Text(title).font(.headline).lineLimit(2)
                if let watch = s.nextReminderWatch { Text(watch).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                Text(date, style: .relative).font(.caption.monospacedDigit()).foregroundStyle(date < .now ? Color.red : Color.secondary)
            } else {
                Text("Nothing scheduled").font(.headline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ServiceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BezelService", provider: SnapshotProvider()) { entry in
            ServiceWidgetView(entry: entry).containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Next Service")
        .description("The next reminder due across your collection.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct BezelWidgetBundle: WidgetBundle {
    var body: some Widget {
        CollectionWidget()
        TodayWidget()
        ServiceWidget()
    }
}
