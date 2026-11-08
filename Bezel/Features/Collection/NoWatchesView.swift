import SwiftUI

struct NoWatchesView: View {
    let router: AppRouter

    var body: some View {
        ContentUnavailableView {
            Label("No Watches", systemImage: "clock")
        } description: {
            Text("Your collection starts here. Add your first watch to track its value, accuracy and history.")
        } actions: {
            Button("Add Watch") { router.perform(.addWatch) }
                .buttonStyle(.borderedProminent)
        }
    }
}
