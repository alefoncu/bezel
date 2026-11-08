import Charts
import SwiftUI

/// A tiny trend line with no axes, for cards.
struct Sparkline: View {
    let points: [ValuePoint]
    var height: CGFloat = 34

    var body: some View {
        if points.count < 2 {
            Color.clear.frame(height: height)
        } else {
            Chart {
                ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                    LineMark(x: .value("Date", point.date), y: .value("Value", point.value))
                        .foregroundStyle(Color.accentColor)
                        .interpolationMethod(.monotone)
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: height)
            .accessibilityHidden(true)
        }
    }
}
