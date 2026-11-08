import SwiftUI

struct SidebarView: View {
    @Bindable var router: AppRouter

    var body: some View {
        List(selection: selection) {
            ForEach(SidebarGroup.allCases) { group in
                Section(group.title) {
                    ForEach(group.sections) { section in
                        Label(section.title, systemImage: section.systemImage)
                            .tag(section)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 300)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            SettingsLink {
                Label("Settings", systemImage: "gearshape")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.m)
        }
    }

    /// The list works with optional selection; the router always has a section.
    private var selection: Binding<AppSection?> {
        Binding(
            get: { router.section },
            set: { if let new = $0 { router.section = new } }
        )
    }
}
