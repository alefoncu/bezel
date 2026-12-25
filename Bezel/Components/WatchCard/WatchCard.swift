import SwiftUI

/// Gallery item: the watch on its plate, then the caption on the page. No box around either.
struct WatchCard: View {
    let watch: Watch
    var isSelected = false
    @State private var isHovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            WatchImageView(watch: watch, maxPixelSize: 620)
                .aspectRatio(4 / 5, contentMode: .fit)
                .clipShape(.rect(cornerRadius: Theme.plateRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.plateRadius, style: .continuous)
                        .strokeBorder(isSelected ? Theme.accent : isHovering ? Theme.ink3 : .clear,
                                      lineWidth: isSelected ? 2 : 1)
                }

            // The catalogue caption: maker, piece, value, and the one thing to know about it.
            VStack(alignment: .leading, spacing: 2) {
                Eyebrow(watch.brand)
                Text(watch.model)
                    .font(.display(17))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(watch.displayName)
                HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                    if let value = watch.currentEstimatedValue {
                        Text(MoneyFormatter(currencyCode: watch.valuationCurrency).string(from: value))
                            .font(.system(size: 13).monospacedDigit())
                            .lineLimit(1)
                            .sensitive()
                    } else {
                        Text("No valuation").font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    if isHovering, let fraction = watch.gainFraction {
                        Text(PercentageFormatter.signedString(fromFraction: fraction))
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(fraction >= 0 ? Theme.good : Theme.overdue)
                            .lineLimit(1)
                            .sensitive()
                    }
                }
                badge
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onHover { isHovering = $0 }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Worn today, or what it needs. At most one, so the grid stays calm.
    @ViewBuilder
    private var badge: some View {
        if watch.ownershipStatus == .owned {
            if WearService.isWorn(watch) {
                pill(loc("Worn Today"), color: Theme.accent)
            } else if let item = AttentionService.items(for: [watch]).first {
                switch item.kind {
                case .timingInProgress: pill(loc("Measuring"), color: Theme.soon)
                case .timingChange: pill(loc("Check Rate"), color: Theme.soon)
                case .serviceOverdue: pill(loc("Overdue"), color: Theme.overdue)
                case .serviceDue: pill(loc("Service Soon"), color: Theme.soon)
                default: EmptyView()
                }
            }
        }
    }

    private func pill(_ text: String, color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6).accessibilityHidden(true)
            Text(text).font(.system(size: 11.5)).foregroundStyle(color).lineLimit(1)
        }
    }
}
