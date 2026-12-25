import Charts
import SwiftUI

/// A wished-for watch as an editorial row: the piece, its market line against the target, and in
/// plain figures how much is left to go.
struct DreamCard: View {
    let watch: Watch
    var isSelected = false

    private var money: MoneyFormatter { MoneyFormatter(currencyCode: watch.valuationCurrency) }

    private var points: [ValuePoint] {
        ValueHistory.downsample(ValueHistory.clip(ValueHistory.points(for: watch), to: .oneYear, now: .now), maxCount: 40)
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: Spacing.xl) {
                plate
                caption.frame(width: 200, alignment: .leading)
                trend.frame(minWidth: 200)
                verdict.frame(width: 210, alignment: .trailing)
            }
            HStack(alignment: .center, spacing: Spacing.l) {
                plate
                caption.frame(minWidth: 130, maxWidth: .infinity, alignment: .leading)
                verdict.frame(width: 190, alignment: .trailing)
            }
        }
        .padding(.vertical, Spacing.l)
        .padding(.horizontal, Spacing.s)
        .background(isSelected ? Theme.accentWash : .clear, in: .rect(cornerRadius: Theme.plateRadius))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var plate: some View {
        WatchImageView(watch: watch, maxPixelSize: 400)
            .frame(width: 128, height: 160)
            .clipShape(.rect(cornerRadius: Theme.plateRadius, style: .continuous))
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 3) {
            Eyebrow(watch.brand)
            Text(watch.model).font(.display(20)).lineLimit(3)
            if !watch.reference.isEmpty {
                Text(watch.reference).font(.system(size: 11.5).monospaced()).foregroundStyle(Theme.ink2)
                    .lineLimit(1).truncationMode(.middle)
            }
        }
    }

    @ViewBuilder
    private var trend: some View {
        let points = points
        if points.count > 1 {
            let target = watch.dreamTarget.map { NSDecimalNumber(decimal: $0).doubleValue }
            let values = points.map(\.value) + [target].compactMap { $0 }
            let low = values.min() ?? 0, high = values.max() ?? 1
            let pad = max((high - low) * 0.12, high * 0.005, 1)
            VStack(alignment: .leading, spacing: 4) {
                Chart {
                    ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                        LineMark(x: .value("Date", point.date), y: .value("Value", point.value))
                            .foregroundStyle(Theme.accent)
                            .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    }
                    if let target {
                        RuleMark(y: .value("Target Price", target))
                            .foregroundStyle(Theme.good)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    }
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .chartYScale(domain: (low - pad)...(high + pad))
                .frame(height: 76)
                Text(target == nil ? loc("Past year") : loc("Past year · dashed line: your target"))
                    .font(.system(size: 11)).foregroundStyle(Theme.ink3).lineLimit(1)
            }
            .sensitive()
            .accessibilityHidden(true)
        } else {
            Text("No price history yet").font(.system(size: 11.5)).foregroundStyle(Theme.ink3)
                .frame(maxWidth: .infinity)
        }
    }

    private var verdict: some View {
        VStack(alignment: .trailing, spacing: 4) {
            headline
            if let value = watch.currentEstimatedValue {
                Text(locf("Today %@", money.string(from: value)))
                    .font(.system(size: 12).monospacedDigit()).foregroundStyle(Theme.ink2).lineLimit(1).sensitive()
            }
            if let target = watch.dreamTarget {
                Text(locf("Target %@", money.string(from: target)))
                    .font(.system(size: 12).monospacedDigit()).foregroundStyle(Theme.ink2).lineLimit(1).sensitive()
            }
            if let change = watch.dreamChangeSinceAdded, change != 0 {
                Text(locf("%@ since added", money.signedString(from: change)))
                    .font(.system(size: 11.5).monospacedDigit())
                    // For a buyer, a falling price is the good news.
                    .foregroundStyle(change < 0 ? Theme.good : Theme.ink3)
                    .lineLimit(1)
                    .sensitive()
            }
        }
        .multilineTextAlignment(.trailing)
    }

    @ViewBuilder
    private var headline: some View {
        switch watch.dreamTargetStatus {
        case .above(let amount, _):
            Text(locf("%@ to go", money.string(from: amount)))
                .font(.figure(24)).lineLimit(1).minimumScaleFactor(0.7).sensitive()
        case .reached:
            Label("At your price", systemImage: "checkmark")
                .font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.good).lineLimit(1)
        case .noTarget:
            Text("No target set").font(.system(size: 15)).foregroundStyle(Theme.ink2)
        case .noValue:
            Text("No estimated value yet").font(.system(size: 15)).foregroundStyle(Theme.ink2)
        }
    }
}
