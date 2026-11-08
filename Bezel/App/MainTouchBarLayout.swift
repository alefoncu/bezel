import SwiftUI

@MainActor
enum MainTouchBarLayout {
    static func make(router: AppRouter) -> TouchBarLayout {
        let sections = AppSection.allCases
        let navigation = TouchBarControl(id: "navigation", title: router.section.title,
            kind: .popover(symbol: router.section.systemImage, controls: [
                TouchBarControl(id: "sections", title: loc("Section"), kind: .scrubber(
                    labels: sections.map(\.title), selected: sections.firstIndex(of: router.section) ?? 0,
                    select: { index in
                        router.searchText = ""
                        router.section = sections[index]
                    })),
            ]))
        let primary: AppAction
        let more: [AppAction]
        switch router.section {
        case .overview, .myWatches:
            primary = .addWatch
            more = [.editWatch, .recordValuation, .startTimingSession, .logWearOnDate]
        case .dreamCollection:
            primary = .addDreamWatch
            more = [.addWatch, .importDocument]
        case .timing:
            primary = router.activeSession(for: router.timingTargetWatchID) == nil ? .startTimingSession : .addMeasurement
            more = [.logWear, .logWearOnDate, .endTimingSession]
        case .maintenance:
            primary = .addServiceRecord
            more = [.addReminder, .logWearOnDate]
        case .documents:
            primary = .importDocument
            more = [.addWatch, .exportCollection]
        case .reports, .insights:
            primary = .exportCollection
            more = [.importDocument, .addWatch]
        }
        var controls: [TouchBarControl] = [navigation, action(primary, id: "primary", router: router, prominent: true)]
        var defaults = ["navigation", TouchBarLayout.space]
        if router.section == .myWatches {
            controls.append(TouchBarControl(id: "viewMode", title: loc("View"),
                kind: .segments(labels: CollectionViewMode.allCases.map(\.title),
                                symbols: CollectionViewMode.allCases.map(\.systemImage),
                                selected: router.viewMode == .gallery ? 0 : 1,
                                select: { router.viewMode = CollectionViewMode.allCases[$0] })))
            controls.append(TouchBarControl(id: "filter", title: loc("Filter"),
                kind: .segments(labels: CollectionFilter.allCases.map(\.title), symbols: nil,
                                selected: router.collectionFilter == .owned ? 0 : 1,
                                select: { router.collectionFilter = CollectionFilter.allCases[$0] })))
            defaults.append("viewMode")
        }
        defaults.append("primary")
        if router.section == .overview || router.section == .myWatches {
            controls.append(action(.logWear, id: "wear", router: router))
            defaults.append("wear")
        }
        controls.append(TouchBarControl(id: "more", title: loc("More Actions"),
            kind: .popover(symbol: "ellipsis", controls: more.map { action($0, id: $0.id, router: router) })))
        controls.append(.button("inspector", loc("Inspector"), symbol: "sidebar.trailing", imageOnly: true,
                                toggled: router.isInspectorPresented) { router.toggleInspector() })
        controls.append(.button("quickActions", loc("Quick Actions…"), symbol: "command", imageOnly: true) {
            router.isQuickActionsPresented = true
        })
        defaults += [TouchBarLayout.space, "more", "inspector"]
        let blocked = router.activeSheet != nil || router.isQuickActionsPresented ||
            !router.pendingDeletion.isEmpty || router.pendingAcquisition != nil ||
            router.errorMessage != nil || router.isImportingDocuments || router.isExportingBackup
        return TouchBarLayout(id: "main.\(router.section.rawValue)", controls: controls,
                              defaults: defaults, principal: "primary", enabled: !blocked)
    }

    private static func action(_ action: AppAction, id: String, router: AppRouter,
                               prominent: Bool = false) -> TouchBarControl {
        let title: String
        switch action {
        case .editWatch: title = loc("Edit")
        case .recordValuation: title = loc("Value")
        case .logWear: title = loc("Wear Today")
        case .logWearOnDate: title = loc("Log Wear on Another Day…")
        case .startTimingSession, .addMeasurement: title = loc("Measure")
        default: title = action.title
        }
        return .button(id, title, symbol: action.systemImage, prominent: prominent,
                       enabled: router.canPerform(action)) { router.perform(action) }
    }
}
