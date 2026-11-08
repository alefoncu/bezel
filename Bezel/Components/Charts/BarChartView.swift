import Charts
import SwiftUI

struct BarItem: Identifiable, Equatable {
    var label: String
    var value: Double
    /// What to print at the end of the bar.
    var valueText: String
    var id: String { label }
}

/// Horizontal bars with the value written at the end. Used instead of pie charts: lengths are easy to compare.
struct HorizontalBarChart: View {
    let items: [BarItem]
    var accessibilityTitle: String

    var body: some View {
        if items.isEmpty {
            Text("Nothing to show yet.").foregroundStyle(.secondary)
        } else {
            Chart(items) { item in
                BarMark(x: .value("Value", item.value), y: .value("Item", item.label))
                    .foregroundStyle(Color.accentColor.opacity(0.75))
                    .cornerRadius(3)
                    .annotation(position: .trailing, spacing: 6) {
                        Text(item.valueText).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
            }
            .chartYScale(domain: items.map(\.label))
            .chartXAxis(.hidden)
            .chartXScale(domain: 0...((items.map(\.value).max() ?? 1) * 1.35 + 0.0001))
            .frame(height: CGFloat(items.count) * 30 + 12)
            .accessibilityLabel(accessibilityTitle)
            .accessibilityValue(items.map { "\($0.label): \($0.valueText)" }.joined(separator: ". "))
        }
    }
}
