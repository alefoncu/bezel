import SwiftUI

/// In-app help: how things work, the keyboard shortcuts, and what happens to your data.
struct HelpView: View {
    private let shortcuts: [(keys: String, action: String)] = [
        ("⌘K", loc("Quick Actions: run a command or jump to a watch")),
        ("⌘N", loc("Add a watch")),
        ("⌘F", loc("Search the collection")),
        ("⌥⌘I", loc("Show or hide the inspector")),
        ("⌘1 / ⌘2", loc("Gallery view / list view in My Watches")),
        ("⇧⌘O", loc("Open the selected watch in its own window")),
        ("⇧⌘I", loc("Import a document")),
        ("Return", loc("Open the selected watch")),
        ("Space", loc("Quick Look the selected document")),
        ("⌘,", loc("Settings")),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                Text("Bezel Help").font(.largeTitle.weight(.semibold)).accessibilityAddTraits(.isHeader)

                block(loc("Your collection, in one place"), """
                    Every watch has three sides: its value (what you paid and what it's worth), its health (accuracy and service) and its history (valuations, timing, service, documents and wear). Open a watch in its own window for the full picture, or select it to see the essentials in the inspector.
                    """)
                block(loc("Values are estimates"), """
                    Market values are figures you record yourself. They are estimates, never transaction prices, and every change is kept in the watch's valuation history. The app doesn't look prices up online. This app is for managing your collection: it has no marketplace, listings or purchase links.
                    """)
                block(loc("How timing works"), """
                    Press SYNC when the watch's second hand reaches 12. The app compares your press with the true time, and repeated measurements, hours or days apart, give a rate in seconds per day. Human timing is accurate to about a quarter of a second, so short sessions have wide uncertainty and are marked low confidence. It is an estimate of how your watch runs, not a substitute for a watchmaker's equipment, and it never diagnoses a fault.
                    """)
                block(loc("Wear"), """
                    Use Wear Today in the toolbar to mark the watch you're wearing. Whole days are enough; start and end times are optional. Insights shows how much you wear each watch and what each wear has cost.
                    """)
                block(loc("Your data and privacy"), """
                    Everything is stored on this Mac. Nothing is sent to any server: not serial numbers, prices, documents or photos. Use Reports to export spreadsheets, or Full Backup for a complete JSON copy. Settings > Data & Backup shows where the files live.
                    """)

                VStack(alignment: .leading, spacing: Spacing.s) {
                    Text("Keyboard Shortcuts").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    Grid(alignment: .leading, horizontalSpacing: Spacing.xl, verticalSpacing: Spacing.s) {
                        ForEach(shortcuts, id: \.keys) { item in
                            GridRow {
                                Text(item.keys).font(.body.monospaced()).foregroundStyle(.secondary)
                                Text(item.action)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .padding(Spacing.xxl)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .frame(minWidth: 520, minHeight: 420)
    }

    private func block(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title).font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            Text(text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
