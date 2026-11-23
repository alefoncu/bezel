import SwiftUI

/// A dream watch: photo, estimate, change since added, and how far it is from the target.
struct DreamCard: View {
    let watch: Watch
    var isSelected = false

    private var money: MoneyFormatter { MoneyFormatter(currencyCode: watch.valuationCurrency) }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            WatchImageView(fileName: watch.primaryImageFileName, maxPixelSize: 560, identity: watch.marketIdentity)
                .aspectRatio(4 / 3, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 10))
                .overlay(alignment: .topLeading) { priorityBadge }

            VStack(alignment: .leading, spacing: 2) {
                Text(watch.brand.uppercased()).font(.caption.weight(.medium)).foregroundStyle(.secondary).lineLimit(1)
                Text(watch.model).font(.headline).lineLimit(2)
                if !watch.reference.isEmpty {
                    Text(watch.reference).font(.caption.monospaced()).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
            }

            HStack(alignment: .firstTextBaseline) {
                if let value = watch.currentEstimatedValue {
                    Text(money.string(from: value)).font(.title3.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.7).sensitive()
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
        .padding(Spacing.s)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.16) : .clear)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1.5)
        }
        .contentShape(.rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var targetRow: some View {
        let status = watch.dreamTargetStatus
        VStack(alignment: .leading, spacing: 2) {
            if let target = watch.dreamTarget {
                Text("Target \(money.string(from: target))").font(.caption).foregroundStyle(.secondary).sensitive()
            }
            Label(status.summary(currencyCode: watch.valuationCurrency),
                  systemImage: status.isReached ? "checkmark.circle.fill" : "scope")
                .font(.callout)
                .foregroundStyle(status.isReached ? Color.green : .secondary)
                .lineLimit(2)
        }
    }

    @ViewBuilder
    private var priorityBadge: some View {
        if let priority = watch.dreamMetadata?.priority, priority != .medium {
            Text("\(priority.title) priority")
                .font(.caption2.weight(.semibold))
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(.regularMaterial, in: .capsule)
                .padding(Spacing.s)
        }
    }
}
