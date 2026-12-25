import SwiftUI

struct EventRow: View {
    let event: WatchEvent

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.m) {
            Image(systemName: event.kind.systemImage)
                .foregroundStyle(.secondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(event.title).lineLimit(2).modifier(ConditionalSensitive(isOn: event.isSensitive))
                if !event.detail.isEmpty {
                    Text(event.detail).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                        .modifier(ConditionalSensitive(isOn: event.isSensitive))
                }
            }
            Spacer(minLength: Spacing.m)
            Text(event.date.formatted(date: .abbreviated, time: .omitted))
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.vertical, Spacing.s)
        .accessibilityElement(children: .combine)
    }
}

/// Label/value rows under a small heading, used by the Value and Details tabs.
struct DetailSection: View {
    let title: String
    let rows: [(label: String, value: String?)]
    var footnote: String?
    /// Labels whose values are private figures, blurred while Hide Values is on.
    var sensitiveLabels: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(title).font(.system(size: 13, weight: .semibold)).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    HStack(alignment: .firstTextBaseline) {
                        Text(row.label).foregroundStyle(.secondary)
                        Spacer(minLength: Spacing.l)
                        if let value = row.value, !value.isEmpty {
                            Text(value).multilineTextAlignment(.trailing).textSelection(.enabled)
                                .modifier(ConditionalSensitive(isOn: sensitiveLabels.contains(row.label)))
                        } else {
                            Text("—").foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.vertical, 7)
                    .accessibilityElement(children: .combine)
                    if index < rows.count - 1 { Hairline() }
                }
            }
            if let footnote {
                Text(footnote).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

/// Applies `.sensitive()` only when asked.
struct ConditionalSensitive: ViewModifier {
    let isOn: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if isOn { content.sensitive() } else { content }
    }
}
