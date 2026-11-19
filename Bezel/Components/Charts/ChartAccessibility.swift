import Accessibility
import SwiftUI

/// Audio Graphs support: lets VoiceOver users hear a chart's shape and step through its values.
struct ValueChartDescriptor: AXChartDescriptorRepresentable {
    let points: [ValuePoint]
    let currencyCode: String

    func makeChartDescriptor() -> AXChartDescriptor {
        let money = MoneyFormatter(currencyCode: currencyCode)
        let times = points.map { $0.date.timeIntervalSince1970 }
        let values = points.map(\.value)
        let xRange = (times.min() ?? 0)...max(times.max() ?? 1, (times.min() ?? 0) + 1)
        let yRange = (values.min() ?? 0)...max(values.max() ?? 1, (values.min() ?? 0) + 1)

        let xAxis = AXNumericDataAxisDescriptor(title: String(localized: "Date"), range: xRange, gridlinePositions: []) {
            Date(timeIntervalSince1970: $0).formatted(date: .abbreviated, time: .omitted)
        }
        let yAxis = AXNumericDataAxisDescriptor(title: String(localized: "Value"), range: yRange, gridlinePositions: []) {
            money.string(from: Decimal($0))
        }
        let series = AXDataSeriesDescriptor(
            name: String(localized: "Estimated value"),
            isContinuous: true,
            dataPoints: points.map { AXDataPoint(x: $0.date.timeIntervalSince1970, y: $0.value) }
        )
        return AXChartDescriptor(
            title: String(localized: "Value history"),
            summary: nil,
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: [series]
        )
    }
}

struct RateChartDescriptor: AXChartDescriptorRepresentable {
    let points: [RatePoint]

    func makeChartDescriptor() -> AXChartDescriptor {
        let times = points.map { $0.date.timeIntervalSince1970 }
        let rates = points.map(\.rate)
        let xRange = (times.min() ?? 0)...max(times.max() ?? 1, (times.min() ?? 0) + 1)
        let yRange = (rates.min() ?? -1)...max(rates.max() ?? 1, (rates.min() ?? -1) + 1)

        let xAxis = AXNumericDataAxisDescriptor(title: String(localized: "Date"), range: xRange, gridlinePositions: []) {
            Date(timeIntervalSince1970: $0).formatted(date: .abbreviated, time: .omitted)
        }
        let yAxis = AXNumericDataAxisDescriptor(title: String(localized: "Rate"), range: yRange, gridlinePositions: [0]) {
            TimingRateFormatter.string(secondsPerDay: $0)
        }
        let series = AXDataSeriesDescriptor(
            name: String(localized: "Rate"),
            isContinuous: false,
            dataPoints: points.map { AXDataPoint(x: $0.date.timeIntervalSince1970, y: $0.rate) }
        )
        return AXChartDescriptor(title: String(localized: "Rate history"), summary: nil, xAxis: xAxis, yAxis: yAxis,
                                 additionalAxes: [], series: [series])
    }
}

/// Draws a chart in from the left once, unless motion is reduced.
struct ChartRevealModifier: ViewModifier {
    @State private var revealed = false

    func body(content: Content) -> some View {
        MotionReader { allowed in
            content
                .mask(alignment: .leading) {
                    GeometryReader { proxy in
                        Rectangle().frame(width: allowed && !revealed ? 0 : proxy.size.width)
                    }
                }
                .onAppear {
                    guard allowed else { revealed = true; return }
                    withAnimation(.easeOut(duration: 0.9)) { revealed = true }
                }
        }
    }
}

extension View {
    func chartReveal() -> some View { modifier(ChartRevealModifier()) }
}
