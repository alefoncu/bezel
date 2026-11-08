import AppKit
import SwiftUI

/// A description of native controls; closures are refreshed without replacing the bar or its
/// customization. No first responder is changed, so text editing keeps its system Touch Bar.
@MainActor
struct TouchBarControl {
    enum Kind {
        case button(symbol: String?, prominent: Bool, run: () -> Void)
        case segments(labels: [String], symbols: [String]?, selected: Int, select: (Int) -> Void)
        case scrubber(labels: [String], selected: Int, select: (Int) -> Void)
        case popover(symbol: String, controls: [TouchBarControl])
        case clock
    }

    let id: String
    let title: String
    var enabled = true
    var imageOnly = false
    var toggled: Bool?
    var kind: Kind

    var structure: String {
        switch kind {
        case .button: "button"
        case .segments: "segments"
        case .scrubber: "scrubber"
        case .popover: "popover"
        case .clock: "clock"
        }
    }

    static func button(_ id: String, _ title: String, symbol: String? = nil,
                       prominent: Bool = false, enabled: Bool = true, imageOnly: Bool = false, toggled: Bool? = nil,
                       run: @escaping () -> Void) -> Self {
        Self(id: id, title: title, enabled: enabled, imageOnly: imageOnly, toggled: toggled,
             kind: .button(symbol: symbol, prominent: prominent, run: run))
    }
}

@MainActor
struct TouchBarLayout {
    let id: String
    var controls: [TouchBarControl]
    var defaults: [String]
    var principal: String?
    var customizable = true
    var enabled = true

    static let space = "__space"
}

@MainActor
final class NativeTouchBarController: NSObject, NSTouchBarDelegate {
    private(set) var bar = NSTouchBar()
    private var layout: TouchBarLayout
    private var items: [String: NSTouchBarItem] = [:]
    private var children: [String: NativeTouchBarController] = [:]
    weak var enclosingPopover: NSPopoverTouchBarItem?
    var canInteract: () -> Bool = { true }

    init(layout: TouchBarLayout) {
        self.layout = layout
        super.init()
        build()
    }

    private func identifier(_ id: String) -> NSTouchBarItem.Identifier {
        id == TouchBarLayout.space ? .flexibleSpace : .init("com.chronocomparador.touchbar.\(layout.id).\(id)")
    }

    private func build() {
        bar = NSTouchBar()
        bar.delegate = self
        bar.defaultItemIdentifiers = layout.defaults.map(identifier)
        if layout.customizable {
            bar.customizationIdentifier = .init("com.chronocomparador.touchbar.\(layout.id)")
            bar.customizationAllowedItemIdentifiers = layout.controls.map { identifier($0.id) } + [.flexibleSpace]
        }
        bar.principalItemIdentifier = layout.principal.map(identifier)
    }

    /// Returns true only when the window needs to install a different bar.
    @discardableResult
    func update(_ next: TouchBarLayout) -> Bool {
        let rebuild = layout.id != next.id || layout.defaults != next.defaults ||
            layout.customizable != next.customizable ||
            layout.controls.map(\.id) != next.controls.map(\.id) ||
            layout.controls.map(\.structure) != next.controls.map(\.structure)
        layout = next
        if rebuild {
            children.values.forEach { $0.enclosingPopover?.dismissPopover(nil) }
            children.removeAll()
            items.removeAll()
            build()
        } else {
            bar.principalItemIdentifier = layout.principal.map(identifier)
            for control in layout.controls {
                if let item = items[control.id] { configure(item, with: control) }
            }
        }
        return rebuild
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier itemIdentifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard let control = layout.controls.first(where: { identifier($0.id) == itemIdentifier }) else { return nil }
        if let item = items[control.id] { return item }
        let item: NSTouchBarItem
        switch control.kind {
        case .popover:
            item = NSPopoverTouchBarItem(identifier: itemIdentifier)
        default:
            let custom = NSCustomTouchBarItem(identifier: itemIdentifier)
            switch control.kind {
            case .button:
                let button = NSButton(title: "", target: self, action: #selector(press(_:)))
                button.bezelStyle = .rounded
                button.identifier = .init(control.id)
                custom.view = button
            case .segments:
                let segments = NSSegmentedControl()
                segments.trackingMode = .selectOne
                segments.segmentStyle = .rounded
                segments.target = self
                segments.action = #selector(selectSegment(_:))
                segments.identifier = .init(control.id)
                custom.view = segments
            case .clock:
                custom.view = TouchBarClock()
            case .scrubber:
                custom.view = TouchBarScrubber()
            case .popover: break
            }
            item = custom
        }
        items[control.id] = item
        configure(item, with: control)
        return item
    }

    private func configure(_ item: NSTouchBarItem, with control: TouchBarControl) {
        let enabled = layout.enabled && control.enabled
        item.visibilityPriority = control.id == layout.principal ? .high : .normal
        if let popover = item as? NSPopoverTouchBarItem,
           case .popover(let symbol, let controls) = control.kind {
            popover.customizationLabel = control.title
            popover.collapsedRepresentationLabel = control.title
            popover.collapsedRepresentationImage = NSImage(systemSymbolName: symbol, accessibilityDescription: control.title)
            let nested = TouchBarLayout(id: "\(layout.id).\(control.id)", controls: controls,
                                        defaults: controls.map(\.id), customizable: false, enabled: enabled)
            let child = children[control.id] ?? NativeTouchBarController(layout: nested)
            child.enclosingPopover = popover
            child.canInteract = { [weak self] in self?.canInteract() == true }
            child.update(nested)
            children[control.id] = child
            popover.popoverTouchBar = child.bar
            popover.showsCloseButton = true
            (popover.collapsedRepresentation as? NSControl)?.isEnabled = enabled
            popover.collapsedRepresentation.setAccessibilityLabel(control.title)
            if !enabled { popover.dismissPopover(nil) }
        }
        guard let custom = item as? NSCustomTouchBarItem else { return }
        custom.customizationLabel = control.title
        switch control.kind {
        case .button(let symbol, let prominent, _):
            guard let button = custom.view as? NSButton else { return }
            button.title = control.imageOnly ? "" : control.title
            button.image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: control.title) }
            button.imagePosition = symbol == nil ? .noImage : (control.imageOnly ? .imageOnly : .imageLeading)
            button.setButtonType(control.toggled == nil ? .momentaryPushIn : .pushOnPushOff)
            button.state = control.toggled == true ? .on : .off
            button.bezelColor = prominent ? .controlAccentColor : nil
            button.isEnabled = enabled
            button.setAccessibilityLabel(control.title)
        case .segments(let labels, let symbols, let selected, _):
            guard let segments = custom.view as? NSSegmentedControl else { return }
            segments.segmentCount = labels.count
            segments.isEnabled = enabled
            segments.setAccessibilityLabel(control.title)
            for index in labels.indices {
                segments.setLabel(symbols == nil ? labels[index] : "", forSegment: index)
                segments.setImage(symbols.flatMap { NSImage(systemSymbolName: $0[index], accessibilityDescription: labels[index]) }, forSegment: index)
                segments.setToolTip(labels[index], forSegment: index)
                segments.setWidth(symbols == nil ? 0 : 42, forSegment: index)
            }
            segments.selectedSegment = selected
        case .scrubber(let labels, let selected, let select):
            guard let scrubber = custom.view as? TouchBarScrubber else { return }
            scrubber.configure(labels: labels, selected: selected, enabled: enabled) { [weak self] index in
                guard let self, self.canInteract() else { return }
                self.enclosingPopover?.dismissPopover(nil)
                select(index)
            }
            scrubber.setAccessibilityLabel(control.title)
        default: break
        }
    }

    @objc private func press(_ sender: NSButton) {
        guard layout.enabled, canInteract(), let id = sender.identifier?.rawValue,
              let control = layout.controls.first(where: { $0.id == id }), control.enabled,
              case .button(_, _, let run) = control.kind else { return }
        enclosingPopover?.dismissPopover(nil)
        run()
    }

    @objc private func selectSegment(_ sender: NSSegmentedControl) {
        guard layout.enabled, canInteract(), let id = sender.identifier?.rawValue,
              let control = layout.controls.first(where: { $0.id == id }), control.enabled,
              case .segments(let labels, _, _, let select) = control.kind,
              labels.indices.contains(sender.selectedSegment) else { return }
        enclosingPopover?.dismissPopover(nil)
        select(sender.selectedSegment)
    }
}

/// Native horizontal scrolling keeps navigation readable in every localization.
private final class TouchBarScrubber: NSScrubber, NSScrubberDataSource, @preconcurrency NSScrubberFlowLayoutDelegate {
    private var labels: [String] = []
    private var enabled = true
    private var choose: ((Int) -> Void)?

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 560, height: 30))
        mode = .free
        isContinuous = false
        showsArrowButtons = true
        selectionBackgroundStyle = .roundedBackground
        scrubberLayout = NSScrubberFlowLayout()
        dataSource = self
        delegate = self
        register(NSScrubberTextItemView.self, forItemIdentifier: .init("section"))
        widthAnchor.constraint(equalToConstant: 560).isActive = true
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(labels: [String], selected: Int, enabled: Bool, choose: @escaping (Int) -> Void) {
        let changed = self.labels != labels
        self.labels = labels
        self.enabled = enabled
        self.choose = choose
        alphaValue = enabled ? 1 : 0.4
        if changed { reloadData() }
        if selectedIndex != selected {
            selectedIndex = selected
            if labels.indices.contains(selected) { scrollItem(at: selected, to: .none) }
        }
    }

    func numberOfItems(for scrubber: NSScrubber) -> Int { labels.count }

    func scrubber(_ scrubber: NSScrubber, viewForItemAt index: Int) -> NSScrubberItemView {
        let view = makeItem(withIdentifier: .init("section"), owner: nil) as! NSScrubberTextItemView
        view.textField.stringValue = labels[index]
        view.setAccessibilityLabel(labels[index])
        return view
    }

    func scrubber(_ scrubber: NSScrubber, didSelectItemAt selectedIndex: Int) {
        guard enabled, labels.indices.contains(selectedIndex) else { return }
        choose?(selectedIndex)
    }

    func scrubber(_ scrubber: NSScrubber, layout: NSScrubberFlowLayout, sizeForItemAt index: Int) -> NSSize {
        let width = (labels[index] as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 15)]).width
        return NSSize(width: max(80, width + 32), height: 30)
    }
}

private final class TouchBarClock: NSTextField {
    private var timer: Timer?

    init() {
        super.init(frame: .zero)
        isEditable = false
        isSelectable = false
        isBezeled = false
        drawsBackground = false
        textColor = .labelColor
        font = .monospacedDigitSystemFont(ofSize: 17, weight: .medium)
        alignment = .center
        setAccessibilityLabel(loc("Reference time"))
        widthAnchor.constraint(equalToConstant: 150).isActive = true
        tick()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate()
        timer = nil
        if window != nil {
            tick()
            timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
        }
    }

    private func tick() {
        stringValue = Date.now.formatted(.dateTime.hour().minute().second().secondFraction(.fractional(2)))
    }
}

struct NativeTouchBarHost: NSViewRepresentable {
    let layout: TouchBarLayout

    func makeNSView(context: Context) -> InstallationView { InstallationView(layout: layout) }
    func updateNSView(_ view: InstallationView, context: Context) { view.update(layout) }
    static func dismantleNSView(_ view: InstallationView, coordinator: ()) { view.uninstall() }

    final class InstallationView: NSView {
        let controller: NativeTouchBarController
        private weak var installedWindow: NSWindow?
        private var previous: NSTouchBar?

        init(layout: TouchBarLayout) {
            controller = NativeTouchBarController(layout: layout)
            super.init(frame: .zero)
        }
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window !== installedWindow else { return }
            uninstall()
            if let window {
                installedWindow = window
                previous = window.touchBar
                controller.canInteract = { [weak window] in
                    guard let window else { return false }
                    return window.attachedSheet == nil
                }
                window.touchBar = controller.bar
            }
        }

        func update(_ layout: TouchBarLayout) {
            let owned = installedWindow?.touchBar === controller.bar
            if controller.update(layout), owned { installedWindow?.touchBar = controller.bar }
        }

        func uninstall() {
            if installedWindow?.touchBar === controller.bar { installedWindow?.touchBar = previous }
            installedWindow = nil
            previous = nil
            controller.canInteract = { false }
        }
    }
}

extension View {
    func nativeTouchBar(_ layout: TouchBarLayout) -> some View {
        background { NativeTouchBarHost(layout: layout).frame(width: 0, height: 0) }
    }

    func nativeDialogTouchBar(_ id: String, confirmTitle: String, canConfirm: Bool,
                              cancel: @escaping () -> Void, confirm: @escaping () -> Void) -> some View {
        nativeTouchBar(TouchBarLayout(id: "dialog.\(id)", controls: [
            .button("cancel", loc("Cancel"), run: cancel),
            .button("confirm", confirmTitle, symbol: "checkmark", prominent: true, enabled: canConfirm, run: confirm),
        ], defaults: ["cancel", TouchBarLayout.space, "confirm", TouchBarLayout.space],
           principal: "confirm", customizable: false))
    }
}
