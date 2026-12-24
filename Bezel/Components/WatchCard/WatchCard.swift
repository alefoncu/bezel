import SwiftUI

/// Gallery item: the watch on its stage, then brand, model, value and the one thing to know about it.
struct WatchCard: View {
    let watch: Watch
    var isSelected = false
    @State private var isHovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WatchImageView(watch: watch, maxPixelSize: 620)
                .aspectRatio(1, contentMode: .fit)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Eyebrow(watch.brand)
                Text(watch.model)
                    .font(.display(17))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(watch.displayName)
                HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                    if let value = watch.currentEstimatedValue {
                        Text(MoneyFormatter(currencyCode: watch.valuationCurrency).string(from: value))
                            .font(.system(size: 13.5, weight: .semibold).monospacedDigit())
                            .lineLimit(1)
                            .sensitive()
                    } else {
                        Text("No valuation").font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    if let fraction = watch.gainFraction {
                        Text(PercentageFormatter.signedString(fromFraction: fraction))
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(fraction >= 0 ? Theme.good : .secondary)
                            .lineLimit(1)
                            .sensitive()
                    }
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, Spacing.m + 2)
            .padding(.vertical, Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.surface)
        .overlay(alignment: .topLeading) { badge.padding(Spacing.m - 2) }
        .clipShape(.rect(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .strokeBorder(isSelected ? Theme.accent : Theme.hairline, lineWidth: isSelected ? 2 : 1)
        }
        .shadow(color: .black.opacity(isHovering ? 0.22 : 0), radius: 14, y: 6)
        .offset(y: isHovering ? -3 : 0)
        .onHover { isHovering = $0 }
        .bezelAnimation(.smooth(duration: 0.2), value: isHovering)
        .contentShape(.rect(cornerRadius: Theme.cardRadius))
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
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(Theme.surface.opacity(0.92), in: .capsule)
            .overlay(Capsule().strokeBorder(color.opacity(0.55)))
    }
}
