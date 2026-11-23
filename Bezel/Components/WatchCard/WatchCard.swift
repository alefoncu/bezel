import SwiftUI

/// Gallery item: photography first, then a short hierarchy. Not a SaaS card.
struct WatchCard: View {
    let watch: Watch
    var isSelected = false
    @State private var isHovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            WatchImageView(fileName: watch.primaryImageFileName, maxPixelSize: 520, identity: watch.marketIdentity)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 2) {
                Text(watch.brand.uppercased())
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(watch.model)
                    .font(.headline)
                    .lineLimit(2, reservesSpace: true)
                if !watch.reference.isEmpty {
                    Text(watch.reference)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            if let value = watch.currentEstimatedValue {
                Text(MoneyFormatter(currencyCode: watch.valuationCurrency).string(from: value))
                    .font(.title3.monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .sensitive()
            } else {
                Text("No valuation")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: Spacing.s) {
                if let fraction = watch.gainFraction {
                    Text(PercentageFormatter.signedString(fromFraction: fraction)).sensitive()
                }
                if let rate = watch.latestTimingRate {
                    Text(TimingRateFormatter.string(secondsPerDay: rate))
                }
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .padding(Spacing.s)
        .glassEffect(
            isSelected ? .regular.tint(Color.accentColor.opacity(0.28)) : (isHovering ? .regular : .identity),
            in: .rect(cornerRadius: 14)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1.5)
        }
        .onHover { isHovering = $0 }
        .bezelAnimation(.smooth(duration: 0.2), value: isHovering)
        .bezelAnimation(.smooth(duration: 0.2), value: isSelected)
        .contentShape(.rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
