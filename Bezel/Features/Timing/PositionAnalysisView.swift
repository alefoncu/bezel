import SwiftUI

/// Rate by position and, when the data supports it, an overnight suggestion.
struct PositionAnalysisView: View {
    let rates: [PositionRate]
    let suggestion: OvernightSuggestion?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Position Analysis").font(.headline).accessibilityAddTraits(.isHeader)
            if rates.isEmpty {
                Text("Rates by position appear once you record measurements with a position, such as on the wrist overnight and dial up.")
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(rates.enumerated()), id: \.offset) { index, rate in
                        row(rate)
                        if index < rates.count - 1 { Divider() }
                    }
                }
                if let suggestion {
                    suggestionView(suggestion)
                } else {
                    Text("A best overnight position is suggested once the wrist and at least two resting positions each have 12 hours of data.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func row(_ rate: PositionRate) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(rate.position.title)
            Spacer()
            if rate.isReliable {
                Text(TimingRateFormatter.string(secondsPerDay: rate.rate)).monospacedDigit()
                Text("± \(rate.uncertainty.formatted(.number.precision(.fractionLength(1))))")
                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
            } else {
                Text("Not enough data yet").foregroundStyle(.secondary)
            }
            Text(ElapsedFormatter.string(seconds: rate.observedSeconds))
                .font(.caption).foregroundStyle(.secondary).frame(width: 64, alignment: .trailing)
        }
        .padding(.vertical, 7)
        .accessibilityElement(children: .combine)
    }

    private func suggestionView(_ suggestion: OvernightSuggestion) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Label("Best Overnight Position: \(suggestion.position.title)", systemImage: "moon.stars")
                .font(.callout.weight(.semibold))
            Text("In your measurements this position runs \(TimingRateFormatter.string(secondsPerDay: suggestion.positionRate)), against \(TimingRateFormatter.string(secondsPerDay: suggestion.wristRate)) on the wrist. With about \(Int((suggestion.assumedWornFraction * 100).rounded()))% of the day worn, the day's rate would be about \(TimingRateFormatter.string(secondsPerDay: suggestion.estimatedNetRate)).")
                .font(.callout)
            Text("An estimate from your own data, not regulation advice.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))
    }
}
