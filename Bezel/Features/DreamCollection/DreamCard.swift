import SwiftUI

/// A dream watch: photo, estimate, change since added, and how far it is from the target.
struct DreamCard: View {
    let watch: Watch
    var isSelected = false

    private var money: MoneyFormatter { MoneyFormatter(currencyCode: watch.valuationCurrency) }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            WatchImageView(watch: watch, maxPixelSize: 620)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Eyebrow(watch.brand)
                Text(watch.model).font(.display(18)).lineLimit(2)
                if !watch.reference.isEmpty {
                    Text(watch.reference).font(.caption.monospaced()).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
            }

            HStack(alignment: .firstTextBaseline) {
                if let value = watch.currentEstimatedValue {
                    Text(money.string(from: value)).font(.figure(20)).lineLimit(1).minimumScaleFactor(0.7).sensitive()
                } else {
                    Text("No estimate").foregroundStyle(.secondary)
                }
                Spacer(minLength: Spacing.s)
                if let change = watch.dreamChangeSinceAdded, let fraction = watch.dreamChangeFraction {
                    Label("\(money.signedString(from: change)) (\(PercentageFormatter.signedString(fromFraction: fraction)))",
                          systemImage: change < 0 ? "arrow.down.right" : (change > 0 ? "arrow.up.right" : "equal"))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .labelStyle(.titleAndIcon)
                        .lineLimit(1)
                        .sensitive()
                        .help("Change since added")
                }
            }

            Sparkline(points: ValueHistory.downsample(ValueHistory.clip(ValueHistory.points(for: watch), to: .oneYear, now: .now), maxCount: 40))

            targetRow
        }
        .padding(Spacing.m - 2)
        .background(Theme.surface, in: .rect(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .strokeBorder(isSelected ? Theme.accent : Theme.hairline, lineWidth: isSelected ? 2 : 1)
        }
        .contentShape(.rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var targetRow: some View {
        let status = watch.dreamTargetStatus
        VStack(alignment: .leading, spacing: 4) {
            if let target = watch.dreamTarget {
                Text("Target \(money.string(from: target))").font(.caption).foregroundStyle(.secondary).sensitive()
                if let value = watch.currentEstimatedValue, value > 0 {
                    // How close today's estimate is to the price being waited for.
                    let progress = min(max(NSDecimalNumber(decimal: target / value).doubleValue, 0), 1)
                    GeometryReader { proxy in
                        Capsule().fill(Theme.surfaceRaised)
                            .overlay(alignment: .leading) {
                                Capsule().fill(status.isReached ? Theme.good : Theme.accent).frame(width: proxy.size.width * progress)
                            }
                    }
                    .frame(height: 5)
                    .accessibilityHidden(true)
                }
            }
            Label(status.summary(currencyCode: watch.valuationCurrency),
                  systemImage: status.isReached ? "checkmark.circle.fill" : "scope")
                .font(.callout)
                .foregroundStyle(status.isReached ? Theme.good : .secondary)
                .lineLimit(2)
        }
    }
}
