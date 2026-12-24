import SwiftUI

struct BarItem: Identifiable, Equatable {
    var label: String
    var value: Double
    /// What to print at the end of the bar.
    var valueText: String
    var id: String { label }
}

/// Horizontal bars with the name and value above each one. Used instead of pie charts: lengths are easy
/// to compare, and nothing is ever drawn over the text.
struct HorizontalBarChart: View {
    let items: [BarItem]
    var accessibilityTitle: String

    var body: some View {
        if items.isEmpty {
            Text("Nothing to show yet.").foregroundStyle(.secondary)
        } else {
            let top = max(items.map(\.value).max() ?? 1, 0.0001)
            VStack(alignment: .leading, spacing: Spacing.m - 2) {
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(item.label).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                            Spacer(minLength: Spacing.s)
                            Text(item.valueText).font(.system(size: 12).monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
                        }
                        GeometryReader { proxy in
                            Capsule().fill(Theme.surfaceRaised)
                                .overlay(alignment: .leading) {
                                    Capsule().fill(Theme.accent).frame(width: max(proxy.size.width * item.value / top, item.value > 0 ? 6 : 0))
                                }
                        }
                        .frame(height: 6)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(item.label): \(item.valueText)")
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(accessibilityTitle)
        }
    }
}
