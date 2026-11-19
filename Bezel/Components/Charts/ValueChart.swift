import Charts
import SwiftUI

/// Restrained value-over-time chart: one line, a faint area, hover to read a date and value.
struct ValueChart: View {
    let points: [ValuePoint]
    let currencyCode: String
    /// Optional dashed reference line, e.g. the purchase price.
    var reference: (value: Double, label: String)?
    var height: CGFloat = 200
    /// Shows a button that opens the chart full size in a sheet.
    var allowsExpand = false

    @State private var selectedDate: Date?
    @State private var isExpanded = false

    private var money: MoneyFormatter { MoneyFormatter(currencyCode: currencyCode) }

    private var yDomain: ClosedRange<Double> {
        var values = points.map(\.value)
        if let reference { values.append(reference.value) }
        let low = values.min() ?? 0
        let high = values.max() ?? 1
        let pad = max((high - low) * 0.15, high * 0.01, 1)
        return (low - pad)...(high + pad)
    }

    private var selectedPoint: ValuePoint? {
        guard let selectedDate else { return nil }
        return points.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }
    }

    var body: some View {
        if points.count < 2 {
            Text("Not enough history to draw a chart yet.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: height, alignment: .center)
        } else {
            chart
                .chartReveal()
                .frame(height: height)
                .accessibilityLabel("Value history chart")
                .accessibilityValue(summary)
                .accessibilityChartDescriptor(ValueChartDescriptor(points: points, currencyCode: currencyCode))
                .overlay(alignment: .topLeading) {
                    if allowsExpand {
                        Button("Expand Chart", systemImage: "arrow.up.left.and.arrow.down.right") { isExpanded = true }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.glass)
                            .controlSize(.small)
                            .help("Expand Chart")
                    }
                }
                .sheet(isPresented: $isExpanded) {
                    ChartFocusSheet(title: "Value history") {
                        ValueChart(points: points, currencyCode: currencyCode, reference: reference, height: 480)
                    }
                }
        }
    }

    private var chart: some View {
        let domain = yDomain
        return Chart {
            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                AreaMark(
                    x: .value("Date", point.date),
                    yStart: .value("Base", domain.lowerBound),
                    yEnd: .value("Value", point.value)
                )
                .foregroundStyle(Color.accentColor.opacity(0.12))
                .interpolationMethod(.monotone)

                LineMark(x: .value("Date", point.date), y: .value("Value", point.value))
                    .foregroundStyle(Color.accentColor)
                    .interpolationMethod(.monotone)
            }

            if let reference {
                RuleMark(y: .value(reference.label, reference.value))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(.secondary)
                    .annotation(position: .top, alignment: .leading, spacing: 2) {
                        Text("\(reference.label) \(money.string(from: Decimal(reference.value)))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
            }

            if let selected = selectedPoint {
                RuleMark(x: .value("Selected", selected.date))
                    .foregroundStyle(.secondary.opacity(0.5))
                    .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(selected.date.formatted(date: .abbreviated, time: .omitted))
                                .font(.caption).foregroundStyle(.secondary)
                            Text(money.string(from: Decimal(selected.value)))
                                .font(.callout.weight(.semibold).monospacedDigit())
                        }
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.regularMaterial, in: .rect(cornerRadius: 6))
                    }
                PointMark(x: .value("Selected", selected.date), y: .value("Value", selected.value))
                    .foregroundStyle(Color.accentColor)
            }
        }
        .chartXSelection(value: $selectedDate)
        .chartYScale(domain: domain)
        .chartYAxis {
            AxisMarks(position: .trailing) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let amount = value.as(Double.self) { Text(money.string(from: Decimal(amount))) }
                }
            }
        }
    }

    private var summary: String {
        guard let first = points.first, let last = points.last else { return "" }
        let from = first.date.formatted(date: .abbreviated, time: .omitted)
        let to = last.date.formatted(date: .abbreviated, time: .omitted)
        return "From \(money.string(from: Decimal(first.value))) on \(from) to \(money.string(from: Decimal(last.value))) on \(to)."
    }
}

struct RangePicker: View {
    @Binding var range: HistoryRange

    var body: some View {
        Picker("Range", selection: $range) {
            ForEach(HistoryRange.allCases) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .accessibilityLabel("Time range")
    }
}


/// A chart shown large, for reading values by hovering along it.
struct ChartFocusSheet<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            HStack {
                Text(title).font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            content
            Text("Move the pointer along the chart to read each value.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(Spacing.xl)
        .frame(minWidth: 760, minHeight: 600)
    }
}
