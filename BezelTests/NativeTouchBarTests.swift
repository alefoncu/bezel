import AppKit
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct NativeTouchBarTests {
    private func identifier(_ layout: String, _ item: String) -> NSTouchBarItem.Identifier {
        .init("com.chronocomparador.touchbar.\(layout).\(item)")
    }

    private func button(_ controller: NativeTouchBarController, layout: String, item: String) throws -> NSButton {
        let custom = try #require(controller.touchBar(controller.bar, makeItemForIdentifier: identifier(layout, item)) as? NSCustomTouchBarItem)
        return try #require(custom.view as? NSButton)
    }

    @Test func existingButtonDispatchesTheLatestActionWithoutReplacingTheBar() throws {
        var result = ""
        let controller = NativeTouchBarController(layout: TouchBarLayout(id: "test.dispatch", controls: [
            .button("primary", "Before") { result = "old" }
        ], defaults: ["primary"]))
        let originalBar = controller.bar
        let originalButton = try button(controller, layout: "test.dispatch", item: "primary")
        originalButton.performClick(nil)
        #expect(result == "old")

        let rebuilt = controller.update(TouchBarLayout(id: "test.dispatch", controls: [
            .button("primary", "After") { result = "latest" }
        ], defaults: ["primary"]))
        #expect(!rebuilt)
        #expect(controller.bar === originalBar)
        #expect(try button(controller, layout: "test.dispatch", item: "primary") === originalButton)
        #expect(originalButton.title == "After")
        originalButton.performClick(nil)
        #expect(result == "latest")
    }

    @Test func disabledControlsAndBlockedLayoutsRejectActionsAtDispatch() throws {
        var calls = 0
        func layout(controlEnabled: Bool, layoutEnabled: Bool) -> TouchBarLayout {
            TouchBarLayout(id: "test.disabled", controls: [
                .button("primary", "Run", enabled: controlEnabled) { calls += 1 }
            ], defaults: ["primary"], enabled: layoutEnabled)
        }
        let controller = NativeTouchBarController(layout: layout(controlEnabled: true, layoutEnabled: true))
        let control = try button(controller, layout: "test.disabled", item: "primary")
        control.performClick(nil)
        #expect(calls == 1)
        controller.update(layout(controlEnabled: false, layoutEnabled: true))
        #expect(!control.isEnabled)
        // Exercise the target directly as well: stale queued actions must also be rejected.
        _ = control.sendAction(control.action, to: control.target)
        #expect(calls == 1)
        controller.update(layout(controlEnabled: true, layoutEnabled: false))
        #expect(!control.isEnabled)
        _ = control.sendAction(control.action, to: control.target)
        #expect(calls == 1)
        controller.update(layout(controlEnabled: true, layoutEnabled: true))
        control.performClick(nil)
        #expect(calls == 2)
    }

    @Test func nativeSegmentsReflectSelectionAndDispatchTheCurrentCallback() throws {
        var selected = -1
        func layout(current: Int, multiplier: Int) -> TouchBarLayout {
            TouchBarLayout(id: "test.segments", controls: [
                TouchBarControl(id: "mode", title: "View", kind: .segments(
                    labels: ["Gallery", "List"], symbols: ["square.grid.2x2", "list.bullet"],
                    selected: current, select: { selected = $0 * multiplier }))
            ], defaults: ["mode"])
        }
        let controller = NativeTouchBarController(layout: layout(current: 0, multiplier: 1))
        let item = try #require(controller.touchBar(controller.bar, makeItemForIdentifier: identifier("test.segments", "mode")) as? NSCustomTouchBarItem)
        let control = try #require(item.view as? NSSegmentedControl)
        #expect(control.segmentCount == 2)
        #expect(control.selectedSegment == 0)
        control.selectedSegment = 1
        _ = control.sendAction(control.action, to: control.target)
        #expect(selected == 1)
        #expect(!controller.update(layout(current: 1, multiplier: 10)))
        #expect(control.selectedSegment == 1)
        _ = control.sendAction(control.action, to: control.target)
        #expect(selected == 10)
    }

    @Test func customizationExposesOptionalControlsWithStableIdentifiers() {
        let controller = NativeTouchBarController(layout: TouchBarLayout(id: "test.customization", controls: [
            .button("primary", "Add") {}, .button("optional", "Inspector") {}
        ], defaults: ["primary", TouchBarLayout.space], principal: "primary"))
        #expect(controller.bar.customizationIdentifier == "com.chronocomparador.touchbar.test.customization")
        #expect(controller.bar.defaultItemIdentifiers == [identifier("test.customization", "primary"), .flexibleSpace])
        #expect(controller.bar.customizationAllowedItemIdentifiers.contains(identifier("test.customization", "optional")))
        #expect(controller.bar.principalItemIdentifier == identifier("test.customization", "primary"))
    }

    @Test func activeTimingSessionUpdatesThePrimaryControlWithoutRebuilding() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        var draft = WatchDraft(currency: "EUR")
        draft.brand = "Rolex"
        draft.model = "Submariner"
        let watch = try WatchEditor.create(from: draft, in: container.mainContext)
        let router = AppRouter(section: .timing)
        router.modelContext = container.mainContext
        router.timingWatchID = watch.id
        let initial = MainTouchBarLayout.make(router: router)
        let controller = NativeTouchBarController(layout: initial)
        let originalBar = controller.bar
        let primary = try button(controller, layout: initial.id, item: "primary")
        #expect(primary.isEnabled)
        let originalSymbol = primary.image
        try TimingService.startSession(for: watch, in: container.mainContext)
        #expect(!controller.update(MainTouchBarLayout.make(router: router)))
        #expect(controller.bar === originalBar)
        #expect(try button(controller, layout: initial.id, item: "primary") === primary)
        #expect(primary.image !== originalSymbol)
        primary.performClick(nil)
        #expect(router.activeSheet == .timing(watch.id))
        controller.update(MainTouchBarLayout.make(router: router))
        #expect(!primary.isEnabled)
    }

    @Test func windowModalGuardAlsoBlocksPopoverActions() throws {
        var calls = 0
        let controller = NativeTouchBarController(layout: TouchBarLayout(id: "test.modal", controls: [
            TouchBarControl(id: "more", title: "More", kind: .popover(symbol: "ellipsis", controls: [
                .button("run", "Run") { calls += 1 }
            ]))
        ], defaults: ["more"]))
        controller.canInteract = { false }
        let popover = try #require(controller.touchBar(controller.bar, makeItemForIdentifier: identifier("test.modal", "more")) as? NSPopoverTouchBarItem)
        let item = try #require(popover.popoverTouchBar.item(forIdentifier: identifier("test.modal.more", "run")) as? NSCustomTouchBarItem)
        let button = try #require(item.view as? NSButton)
        button.performClick(nil)
        #expect(calls == 0)
    }

    @Test func navigationScrubberShowsEverySectionAndNavigatesOnlyOnSelection() throws {
        let router = AppRouter(section: .overview)
        let controller = NativeTouchBarController(layout: MainTouchBarLayout.make(router: router))
        let navigation = try #require(controller.touchBar(controller.bar, makeItemForIdentifier: identifier("main.overview", "navigation")) as? NSPopoverTouchBarItem)
        let item = try #require(navigation.popoverTouchBar.item(forIdentifier: identifier("main.overview.navigation", "sections")) as? NSCustomTouchBarItem)
        let scrubber = try #require(item.view as? NSScrubber)
        #expect(scrubber.dataSource?.numberOfItems(for: scrubber) == AppSection.allCases.count)
        #expect(router.section == .overview)
        router.searchText = "Rolex"
        let target = try #require(AppSection.allCases.firstIndex(of: .documents))
        scrubber.delegate?.scrubber?(scrubber, didSelectItemAt: target)
        #expect(router.section == .documents)
        #expect(router.searchText.isEmpty)
    }

    @Test func installationFollowsItsWindowAndRestoresOnlyTheBarItOwns() {
        let layout = TouchBarLayout(id: "test.window", controls: [.button("run", "Run") {}], defaults: ["run"])
        let installation = NativeTouchBarHost.InstallationView(layout: layout)
        let first = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200),
                             styleMask: [.titled], backing: .buffered, defer: false)
        let second = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200),
                              styleMask: [.titled], backing: .buffered, defer: false)
        let original = NSTouchBar()
        first.touchBar = original
        first.contentView?.addSubview(installation)
        #expect(first.touchBar === installation.controller.bar)
        #expect(installation.controller.canInteract())
        installation.removeFromSuperview()
        #expect(first.touchBar === original)
        #expect(!installation.controller.canInteract())
        second.contentView?.addSubview(installation)
        #expect(second.touchBar === installation.controller.bar)
        let replacement = NSTouchBar()
        second.touchBar = replacement
        installation.uninstall()
        #expect(second.touchBar === replacement)
        installation.removeFromSuperview()
    }
}
