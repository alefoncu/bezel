import SwiftUI

/// A caption over a value: the building block for summaries.
struct MetricView: View {
    let title: String
    let value: String
    var detail: String?
    /// Blurred while Privacy Mode is on.
    var isSensitive = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value)
                .font(.title3.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .modifier(OptionalSensitive(isOn: isSensitive))
            if let detail {
                Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct OptionalSensitive: ViewModifier {
    let isOn: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if isOn { content.sensitive() } else { content }
    }
}
