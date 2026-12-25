import SwiftUI

struct BarItem: Identifiable, Equatable {
    var label: String
    var value: Double
    /// What to print at the end of the bar.
    var valueText: String
    /// Printed after `valueText` and never hidden (a count or a share).
    var detail: String = ""
    var id: String { label }
}

/// Horizontal bars with the name and value above each one. Used instead of pie charts: lengths are easy
/// to compare, and nothing is ever drawn over the text.
struct HorizontalBarChart: View {
    let items: [BarItem]
    var accessibilityTitle: String
    /// The values are money: blur them (and only them) while values are hidden.
    var sensitiveValues = false

    var body: some View {
        if items.isEmpty {
            Text("Nothing to show yet.").foregroundStyle(Theme.ink2)
        } else {
            let top = max(items.map(\.value).max() ?? 1, 0.0001)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        Hairline()
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                            Text(item.label).font(.system(size: 13)).lineLimit(1)
                            Spacer(minLength: Spacing.s)
                            Group {
                                if sensitiveValues { Text(item.valueText).sensitive() } else { Text(item.valueText) }
                            }
                            .font(.system(size: 13).monospacedDigit())
                            .lineLimit(1)
                            if !item.detail.isEmpty {
                                Text(item.detail).font(.system(size: 11.5).monospacedDigit()).foregroundStyle(Theme.ink2)
                                    .frame(minWidth: 40, alignment: .trailing)
                            }
                        }
                        GeometryReader { proxy in
                            Rectangle().fill(Theme.accent)
                                .frame(width: max(proxy.size.width * item.value / top, item.value > 0 ? 3 : 0))
                        }
                        .frame(height: 3)
                        .padding(.bottom, Spacing.s)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(accessibilityTitle)
        }
    }
}
