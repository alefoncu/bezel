import SwiftUI

/// In-app help: how things work, the keyboard shortcuts, and what happens to your data.
struct HelpView: View {
    private let shortcuts: [(keys: String, action: String)] = [
        ("⌘N", loc("Add a watch")),
        ("⌘F / ⌘K", loc("Search the collection")),
        ("⌥⌘I", loc("Show or hide document details")),
        ("⌘1 / ⌘2", loc("Gallery view / list view in Watches")),
        ("⌘[", loc("Back")),
        ("⇧⌘O", loc("Open the selected watch in its own window")),
        ("⇧⌘I", loc("Import a document")),
        (loc("Return"), loc("Open the selected watch")),
        (loc("Space"), loc("Quick Look the selected document")),
        ("⌘,", loc("Settings")),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                Text("Bezel Help").font(.largeTitle.weight(.semibold)).accessibilityAddTraits(.isHeader)

                block(loc("Your collection, in one place"), loc("Each watch shows its value, its health and its history. Open it to see everything."))
                block(loc("Values are estimates"), loc("Yours, or the median asking price on Dials. They are not sale prices."))
                block(loc("How timing works"), loc("Press SYNC when the second hand reaches 12. Measure again hours or days later to get seconds per day. It is an estimate, not a watchmaker's equipment."))
                block(loc("Wear"), loc("Use Wear Today to mark the watch you're wearing. Whole days are enough."))
                block(loc("Your data and privacy"), loc("Your data stays on this Mac. For prices and photos, only the reference or your catalog search is sent to Dials."))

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
