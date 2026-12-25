import Charts
import SwiftUI

/// Each session's rate over time, with its uncertainty as a vertical bar. Hollow-looking (faded)
/// points are low-confidence sessions. A dashed line marks zero (a perfectly regulated watch).
struct RateHistoryChart: View {
    let points: [RatePoint]
    var height: CGFloat = 220
    /// Shows a button that opens the chart full size in a sheet.
    var allowsExpand = false

    @State private var selectedDate: Date?
    @State private var isExpanded = false

    private var yDomain: ClosedRange<Double> {
        let highs = points.map { $0.rate + $0.uncertainty } + [0]
        let lows = points.map { $0.rate - $0.uncertainty } + [0]
        let high = highs.max() ?? 1
        let low = lows.min() ?? -1
        let pad = max((high - low) * 0.15, 1)
        return (low - pad)...(high + pad)
    }

    private var selectedPoint: RatePoint? {
        guard let selectedDate else { return nil }
        return points.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }
    }

    var body: some View {
        if points.isEmpty {
            Text("No sessions in this period.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: height)
        } else {
            VStack(spacing: Spacing.s) {
                chart
                    .chartReveal()
                    .frame(height: height)
                    .accessibilityLabel("Rate history chart")
                    .accessibilityValue(summary)
                    .accessibilityChartDescriptor(RateChartDescriptor(points: points))
                HStack {
                    Text("Seconds per day").font(.system(size: 11.5)).foregroundStyle(Theme.ink2)
                    Spacer(minLength: 0)
                    if allowsExpand {
                        Button("Expand Chart", systemImage: "arrow.up.left.and.arrow.down.right") { isExpanded = true }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.cabinetLink)
                            .help("Expand Chart")
                    }
                }
            }
                .sheet(isPresented: $isExpanded) {
                    ChartFocusSheet(title: "Rate history") { RateHistoryChart(points: points, height: 480) }
                }
        }
    }

    private var chart: some View {
        Chart {
            RuleMark(y: .value("Zero", 0))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .foregroundStyle(.secondary)

            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                RuleMark(x: .value("Date", point.date),
                         yStart: .value("Low", point.rate - point.uncertainty),
                         yEnd: .value("High", point.rate + point.uncertainty))
                    .foregroundStyle(Theme.accent.opacity(0.35))
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                LineMark(x: .value("Date", point.date), y: .value("Rate", point.rate))
                    .foregroundStyle(Theme.accent.opacity(0.6))
                    .interpolationMethod(.linear)
                PointMark(x: .value("Date", point.date), y: .value("Rate", point.rate))
                    .foregroundStyle(Theme.accent.opacity(point.confidence == .low ? 0.4 : 1))
                    .symbolSize(point.isActive ? 90 : 60)
            }

            if let selected = selectedPoint {
                RuleMark(x: .value("Selected", selected.date))
                    .foregroundStyle(.secondary.opacity(0.5))
                    .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(selected.date.formatted(date: .abbreviated, time: .omitted))
                                .font(.caption).foregroundStyle(.secondary)
                            Text(TimingRateFormatter.string(secondsPerDay: selected.rate))
                                .font(.callout.weight(.semibold).monospacedDigit())
                            Text("± \(selected.uncertainty.formatted(.number.precision(.fractionLength(1)))) · \(selected.confidence.title) confidence")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.regularMaterial, in: .rect(cornerRadius: 6))
                    }
            }
        }
        .chartXSelection(value: $selectedDate)
        .chartYScale(domain: yDomain)
        .chartYAxis {
            AxisMarks(position: .trailing) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let amount = value.as(Double.self) {
                        Text(amount.formatted(.number.precision(.fractionLength(0)).sign(strategy: .always(includingZero: false))))
                    }
                }
            }
        }
    }

    private var summary: String {
        guard let latest = points.last else { return "" }
        return "\(plural(points.count, "%lld session", "%lld sessions")). \(locf("Latest rate %@.", TimingRateFormatter.string(secondsPerDay: latest.rate)))"
    }
}

struct TimingRangePicker: View {
    @Binding var range: TimingRange

    var body: some View {
        Picker("Range", selection: $range) {
            ForEach(TimingRange.allCases) { Text(loc($0.rawValue)).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .accessibilityLabel("Time range")
    }
}
