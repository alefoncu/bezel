import Charts
import SwiftUI

/// A tiny trend line with no axes, for cards.
struct Sparkline: View {
    let points: [ValuePoint]
    var height: CGFloat = 34
    var filled = false

    var body: some View {
        if points.count < 2 {
            Color.clear.frame(height: height)
        } else {
            let values = points.map(\.value)
            let low = values.min() ?? 0, high = values.max() ?? 1
            let pad = max((high - low) * 0.1, high * 0.005, 1)
            Chart {
                ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                    if filled {
                        AreaMark(x: .value("Date", point.date), yStart: .value("Base", low - pad), yEnd: .value("Value", point.value))
                            .foregroundStyle(LinearGradient(colors: [Theme.accent.opacity(0.28), Theme.accent.opacity(0.02)],
                                                            startPoint: .top, endPoint: .bottom))
                            .interpolationMethod(.monotone)
                    }
                    LineMark(x: .value("Date", point.date), y: .value("Value", point.value))
                        .foregroundStyle(Theme.accent)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.monotone)
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartYScale(domain: (low - pad)...(high + pad))
            .frame(height: height)
            .accessibilityHidden(true)
        }
    }
}
