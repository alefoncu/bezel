import SwiftData
import SwiftUI

/// First-run and empty-collection screen: a plate waiting for its watch, one clear way in and two
/// quieter ones.
struct NoWatchesView: View {
    let router: AppRouter
    @Environment(\.modelContext) private var context
    @Query private var watches: [Watch]
    @State private var errorMessage: String?
    @State private var choosesImport = false

    /// Everything was sold or archived: the records are still there.
    private var hasPastWatches: Bool {
        watches.contains { $0.ownershipStatus == .sold || $0.ownershipStatus == .archived }
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xxl + Spacing.l) {
                plate
                words
            }
            VStack(spacing: Spacing.xl) {
                ClockIllustration(size: 120)
                words
            }
        }
        .padding(Theme.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.canvas)
    }

    private var plate: some View {
        WatchImageView(fileName: nil, brand: "Bezel")
            .frame(width: 280, height: 350)
            .clipShape(.rect(cornerRadius: Theme.plateRadius, style: .continuous))
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            Text(hasPastWatches ? loc("No Watches in Your Collection") : loc("Your Collection Starts Here"))
                .font(.display(30))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Keep your watches, their papers and their value. Everything stays on this Mac.")
                .foregroundStyle(Theme.ink2)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Button("Add a Watch") { router.perform(.addWatch) }
                .buttonStyle(.cabinetPrimary)
                .controlSize(.large)
            VStack(alignment: .leading, spacing: Spacing.s) {
                Hairline()
                if hasPastWatches {
                    Button("See Sold & Archived") {
                        router.collectionFilter = .archived
                        router.go(to: .myWatches)
                    }
                }
                Button("Import a List or Restore a Backup…") { choosesImport = true }
                    .confirmationDialog("Bring Your Data", isPresented: $choosesImport) {
                        Button("Import CSV…") { router.dataRequest = .importCSV }
                        Button("Restore Backup…") { router.dataRequest = .restoreBackup }
                    }
                if !hasPastWatches {
                    Button("Try a Sample") { addSample() }
                        .help("Adds one made-up watch you can delete at any time")
                }
            }
            .buttonStyle(.cabinetLink)
            if let errorMessage { Text(errorMessage).font(.caption).foregroundStyle(Theme.overdue) }
        }
        .frame(width: 320, alignment: .leading)
    }

    /// A made-up watch with enough data to show what Bezel does. It has no reference on purpose, so
    /// no market price is ever requested for it.
    private func addSample() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let watch = Watch(brand: loc("Sample"), model: loc("Field Watch"))
        context.insert(watch)
        watch.productionYear = calendar.component(.year, from: today) - 2
        watch.purchaseDate = calendar.date(byAdding: .year, value: -1, to: today)
        watch.purchasePrice = 1200
        watch.currentEstimatedValue = 1350
        watch.insuranceValue = 1500
        watch.movementType = .manual
        watch.caseDiameter = 38
        watch.caseMaterial = loc("Stainless steel")
        watch.dialDescription = loc("Black")
        watch.braceletOrStrap = loc("Leather strap")
        watch.waterResistance = 100
        watch.powerReserve = 42
        watch.condition = .excellent
        watch.notes = loc("A sample watch to explore Bezel. Delete it any time.")
        do {
            try context.save()
            // Its value history and a few days on the wrist.
            if let bought = watch.purchaseDate {
                try MarketValueService.recordManual(value: 1200, date: bought, for: watch, in: context)
            }
            try MarketValueService.recordManual(value: 1350, date: today, for: watch, in: context)
            for daysAgo in [1, 2, 5, 9] {
                let log = WearLog(date: calendar.date(byAdding: .day, value: -daysAgo, to: today) ?? today)
                context.insert(log)
                log.watch = watch
            }
            try context.save()
            router.reveal(watch)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
