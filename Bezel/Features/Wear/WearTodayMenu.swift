import SwiftData
import SwiftUI

/// One click to say which watch you're wearing. Picking a watch marks it worn today; picking it again
/// takes it back off. Several watches can be worn on one day.
struct WearTodayMenu: View {
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)]) private var watches: [Watch]
    @Environment(\.modelContext) private var context
    @State private var errorMessage: String?

    private var owned: [Watch] { watches.filter { $0.ownershipStatus == .owned } }

    var body: some View {
        Menu("Wear Today", systemImage: "checkmark.circle") {
            ForEach(owned, id: \.id) { watch in
                Toggle(watch.displayName, isOn: Binding(
                    get: { WearService.isWorn(watch) },
                    set: { _ in toggle(watch) }
                ))
            }
        }
        .disabled(owned.isEmpty)
        .help("Mark the watch you're wearing today")
        .alert("Couldn't Update Wear", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func toggle(_ watch: Watch) {
        do { try WearService.toggleToday(watch, in: context) } catch { errorMessage = error.localizedDescription }
    }
}

/// The same one-click toggle as a button, for a single watch.
struct WearTodayButton: View {
    let watch: Watch
    @Environment(\.modelContext) private var context
    @State private var errorMessage: String?

    var body: some View {
        let worn = WearService.isWorn(watch)
        Button(worn ? loc("Worn Today") : loc("Wear Today"), systemImage: worn ? "checkmark.circle.fill" : "checkmark.circle") {
            do { try WearService.toggleToday(watch, in: context) } catch { errorMessage = error.localizedDescription }
        }
        .accessibilityHint(worn ? loc("Removes today's wear") : loc("Marks this watch as worn today"))
        .alert("Couldn't Update Wear", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }
}
