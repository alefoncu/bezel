import SwiftData
import SwiftUI

/// The Timing section: pick a watch, see how it performs.
struct TimingView: View {
    @Bindable var router: AppRouter
    @Query(sort: [SortDescriptor(\Watch.brand), SortDescriptor(\Watch.model)])
    private var allWatches: [Watch]
    @AppStorage(SettingsKey.timingWatchID) private var storedID = ""

    private var watches: [Watch] { allWatches.filter { $0.ownershipStatus == .owned } }

    private var selected: Watch? {
        watches.first { $0.id.uuidString == storedID }
            ?? watches.first { !$0.allTimingSessions.isEmpty }
            ?? watches.first
    }

    var body: some View {
        if let watch = selected {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    HStack(spacing: Spacing.l) {
                        WatchThumbnail(watch: watch, size: 72)
                        ScreenHeader(title: watch.model, eyebrow: watch.brand)
                    }
                    WatchTimingPanel(watch: watch)
                }
                .padding(Spacing.xl)
                .frame(maxWidth: 1000, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .cabinetBackground()
            .id(watch.id)
            .onAppear { router.timingWatchID = watch.id }
            .onChange(of: watch.id) { _, new in router.timingWatchID = new }
            .toolbar {
                ToolbarItem {
                    Picker("Watch", selection: Binding(get: { watch.id.uuidString }, set: { storedID = $0 })) {
                        ForEach(watches, id: \.id) { Text($0.displayName).tag($0.id.uuidString) }
                    }
                    .pickerStyle(.menu)
                    .help("Choose a watch")
                }
            }
        } else {
            NoWatchesView(router: router)
        }
    }
}
