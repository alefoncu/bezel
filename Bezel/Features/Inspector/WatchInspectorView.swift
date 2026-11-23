import SwiftData
import SwiftUI

/// Looks up the selected watch and shows its inspector. Rebuilt when the selection changes,
/// which re-creates the filtered query.
struct WatchInspectorHost: View {
    @Query private var matches: [Watch]
    private let hasSelection: Bool
    let router: AppRouter
    let section: AppSection

    init(watchID: UUID?, router: AppRouter, section: AppSection) {
        let id = watchID ?? UUID()
        _matches = Query(filter: #Predicate<Watch> { $0.id == id })
        hasSelection = watchID != nil
        self.router = router
        self.section = section
    }

    var body: some View {
        if hasSelection, let watch = matches.first {
            if section == .maintenance {
                MaintenanceInspectorView(watch: watch, router: router)
            } else if watch.ownershipStatus == .dream {
                DreamInspectorView(watch: watch, router: router)
            } else {
                WatchInspectorView(watch: watch, router: router)
            }
        } else {
            ContentUnavailableView(
                loc("No Selection"),
                systemImage: "clock",
                description: Text("Select a watch to see its details.")
            )
        }
    }
}

/// Fast facts and actions. Not a copy of the detail screen.
struct WatchInspectorView: View {
    let watch: Watch
    let router: AppRouter
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Form {
            Section {
                WatchImageView(fileName: watch.primaryImageFileName, maxPixelSize: 640, identity: watch.marketIdentity)
                    .frame(maxWidth: .infinity)
                    .frame(height: 140)
                    .clipShape(.rect(cornerRadius: 8))
                    .listRowInsets(EdgeInsets())

                VStack(alignment: .leading, spacing: 2) {
                    Text(watch.brand.uppercased())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(watch.model)
                        .font(.title3.weight(.semibold))
                    if !watch.reference.isEmpty {
                        Text(watch.reference)
                            .font(.callout.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
            }

            Section("Details") {
                if let year = watch.productionYear {
                    LabeledContent("Year", value: String(year))
                }
                if let movement = watch.movementName {
                    LabeledContent("Movement", value: movement)
                }
                LabeledContent("Box", value: watch.boxStatus.title)
                LabeledContent("Papers", value: watch.papersStatus.title)
            }

            Section("Value") {
                if let price = watch.purchasePrice {
                    LabeledContent("Purchase Price", value: MoneyFormatter(currencyCode: watch.purchaseCurrency).string(from: price)).sensitive()
                }
                if let value = watch.currentEstimatedValue {
                    LabeledContent("Estimated Market Value", value: MoneyFormatter(currencyCode: watch.valuationCurrency).string(from: value)).sensitive()
                } else {
                    LabeledContent("Estimated Market Value", value: loc("Not set"))
                }
                if let gain = watch.gainLoss, let fraction = watch.gainFraction {
                    LabeledContent(
                        loc("Gain/Loss"),
                        value: "\(MoneyFormatter(currencyCode: watch.valuationCurrency).signedString(from: gain)) (\(PercentageFormatter.signedString(fromFraction: fraction)))"
                    )
                    .sensitive()
                }
            }

            Section("Status") {
                LabeledContent("Latest Timing", value: watch.latestTimingRate.map { TimingRateFormatter.string(secondsPerDay: $0) } ?? loc("No data"))
                LabeledContent("Timing Health", value: WatchHealthService.assess(watch).status.title)
                LabeledContent("Last Service", value: watch.lastServiceDate.map { RelativeDateFormatter.string(from: $0) } ?? loc("None recorded"))
                if let task = watch.nextDueTask, let due = task.dueDate {
                    LabeledContent("Next Reminder", value: "\(task.title), \(RelativeDateFormatter.string(from: due))")
                }
                LabeledContent("Last Worn", value: watch.lastWornDate.map { RelativeDateFormatter.string(from: $0) } ?? loc("Never logged"))
            }

            Section {
                Button("Open in New Window", systemImage: "macwindow.badge.plus") {
                    openWindow(id: WindowID.watchDetail, value: watch.id)
                }
                WearTodayButton(watch: watch)
                Button("Start Timing Session", systemImage: "gauge.with.needle") {
                    router.activeSheet = .timing(watch.id)
                }
                Button("Edit…", systemImage: "pencil") {
                    router.activeSheet = .editWatch(watch.id)
                }
            }
        }
        .formStyle(.grouped)
    }
}

#if DEBUG
#Preview {
    let container = PersistenceController.makePreviewContainer()
    let watch = (try? container.mainContext.fetch(FetchDescriptor<Watch>()))?.first
    return Group {
        if let watch { WatchInspectorView(watch: watch, router: AppRouter(section: .myWatches)) }
    }
    .frame(width: 300, height: 700)
}
#endif
