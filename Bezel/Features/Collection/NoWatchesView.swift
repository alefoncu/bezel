import SwiftData
import SwiftUI

/// First-run and empty-collection screen: three clear ways in, each with an icon, so it reads at a glance.
struct NoWatchesView: View {
    let router: AppRouter
    @Environment(\.modelContext) private var context
    @State private var errorMessage: String?
    @State private var choosesImport = false

    var body: some View {
        VStack(spacing: Spacing.xl) {
            ClockIllustration(size: 120)
            VStack(spacing: Spacing.xs) {
                Text("Your Collection Starts Here")
                    .font(.display(28))
                    .accessibilityAddTraits(.isHeader)
                Text("Add your first watch to track its value, accuracy and history.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            HStack(alignment: .top, spacing: Spacing.l) {
                step(symbol: "plus.circle.fill", title: loc("Add a Watch"), detail: loc("Enter it by hand."), prominent: true) {
                    router.perform(.addWatch)
                }
                step(symbol: "square.and.arrow.down.fill", title: loc("Bring Your Data"), detail: loc("Import a CSV or a backup.")) {
                    choosesImport = true
                }
                .confirmationDialog("Bring Your Data", isPresented: $choosesImport) {
                    Button("Import CSV…") { router.dataRequest = .importCSV }
                    Button("Restore Backup…") { router.dataRequest = .restoreBackup }
                }
                step(symbol: "sparkles", title: loc("Try a Sample"), detail: loc("Explore with a sample watch.")) {
                    addSample()
                }
            }
            if let errorMessage { Text(errorMessage).font(.caption).foregroundStyle(.red) }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.canvas)
    }

    private func step(symbol: String, title: String, detail: String, prominent: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: Spacing.s) {
                Image(systemName: symbol)
                    .font(.system(size: 28))
                    .foregroundStyle(prominent ? Color.accentColor : .secondary)
                    .symbolRenderingMode(.hierarchical)
                Text(title).font(.headline)
                Text(detail).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .frame(width: 150, height: 110)
            .contentShape(.rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(detail)")
    }

    private func addSample() {
        let watch = Watch(brand: loc("Sample"), model: loc("Field Watch"), reference: "SAMPLE-001")
        watch.purchasePrice = 1200
        watch.currentEstimatedValue = 1350
        watch.notes = loc("A sample watch to explore Bezel. Delete it any time.")
        context.insert(watch)
        do {
            try context.save()
            router.reveal(watch)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
