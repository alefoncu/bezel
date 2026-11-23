import SwiftUI

struct DreamInspectorView: View {
    let watch: Watch
    let router: AppRouter
    @Environment(\.openWindow) private var openWindow

    private var money: MoneyFormatter { MoneyFormatter(currencyCode: watch.valuationCurrency) }

    var body: some View {
        Form {
            Section {
                WatchImageView(fileName: watch.primaryImageFileName, maxPixelSize: 640, identity: watch.marketIdentity)
                    .frame(maxWidth: .infinity).frame(height: 140)
                    .clipShape(.rect(cornerRadius: 8))
                    .listRowInsets(EdgeInsets())
                VStack(alignment: .leading, spacing: 2) {
                    Text(watch.brand.uppercased()).font(.caption).foregroundStyle(.secondary)
                    Text(watch.model).font(.title3.weight(.semibold))
                    if !watch.reference.isEmpty {
                        Text(watch.reference).font(.callout.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }
            }

            Section("Value") {
                LabeledContent("Estimated Market Value", value: watch.currentEstimatedValue.map { money.string(from: $0) } ?? loc("Not set")).sensitive()
                if let added = watch.dreamMetadata?.valueWhenAdded {
                    LabeledContent("Value When Added", value: money.string(from: added)).sensitive()
                }
                if let change = watch.dreamChangeSinceAdded, let fraction = watch.dreamChangeFraction {
                    LabeledContent("Change Since Added", value: "\(money.signedString(from: change)) (\(PercentageFormatter.signedString(fromFraction: fraction)))").sensitive()
                }
            }

            Section("Target") {
                LabeledContent("Target Price", value: watch.dreamTarget.map { money.string(from: $0) } ?? loc("Not set")).sensitive()
                Text(watch.dreamTargetStatus.summary(currencyCode: watch.valuationCurrency))
                    .foregroundStyle(watch.dreamTargetStatus.isReached ? Color.green : .secondary)
                    .sensitive()
                if let meta = watch.dreamMetadata {
                    LabeledContent("Priority", value: meta.priority.title)
                    LabeledContent("Alerts", value: alertSummary(meta))
                    LabeledContent("Added", value: meta.dateAdded.formatted(date: .abbreviated, time: .omitted))
                }
            }

            Section {
                Button("Open in New Window", systemImage: "macwindow.badge.plus") { openWindow(id: WindowID.watchDetail, value: watch.id) }
                Button("Record Valuation…", systemImage: "chart.line.uptrend.xyaxis") { router.activeSheet = .recordValuation(watch.id) }
                Button("Edit…", systemImage: "pencil") { router.activeSheet = .editWatch(watch.id) }
                Button("Move to My Watches…", systemImage: "arrow.right.circle") { router.pendingAcquisition = watch.id }
            }
        }
        .formStyle(.grouped)
    }

    private func alertSummary(_ meta: DreamWatchMetadata) -> String {
        var parts: [String] = []
        if meta.alertWhenBelowTarget { parts.append("at target") }
        if meta.alertOnMaterialChange { parts.append("±\(Int((meta.materialChangeThreshold * 100).rounded()))% change") }
        return parts.isEmpty ? loc("Off") : parts.joined(separator: ", ")
    }
}
