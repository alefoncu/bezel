import SwiftData
import SwiftUI

struct SidebarView: View {
    @Bindable var router: AppRouter
    @Query private var watches: [Watch]

    var body: some View {
        let owned = watches.count { $0.ownershipStatus == .owned }
        let wanted = watches.count { $0.ownershipStatus == .dream }
        let due = MaintenanceOverview.agenda(for: watches).now.count
        return List(selection: selection) {
            Section {
                row(.overview)
                row(.myWatches, badge: owned)
                row(.maintenance, badge: due)
            }
            Section("Library") {
                row(.dreamCollection, badge: wanted)
                row(.insights)
                row(.documents)
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 190, ideal: 214, max: 300)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            SettingsLink {
                Label("Settings", systemImage: "gearshape")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.m)
        }
    }

    private func row(_ section: AppSection, badge: Int = 0) -> some View {
        Label(section.title, systemImage: section.systemImage)
            .badge(badge)
            .tag(section)
    }

    /// Timing has no row of its own and lights up Care. The selection is never `nil`:
    /// going from no selection back to a row crashes SwiftUI's sidebar (seen on macOS 27).
    private var selection: Binding<AppSection?> {
        Binding(
            get: { router.section.sidebarRow ?? router.section },
            set: { if let new = $0 { router.section = new } }
        )
    }
}
