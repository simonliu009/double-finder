import AppKit

/// Lock state of a folder tab. Both locked modes protect the tab from being
/// closed; `.folder` additionally snaps the tab back to the folder captured
/// at lock time whenever the tab is re-activated.
enum TabLockMode {
    case none
    case plain    // "Lock Tab": close protection only, navigation free
    case folder   // "Lock Tab and Folder": close protection + folder memory

    var isLocked: Bool { self != .none }
}

/// A simple horizontal folder-tab bar shown above a panel's file list.
final class TabBarView: NSView {
    static let tabPasteboardType = NSPasteboard.PasteboardType("com.doublefinder.folder-tab")

    /// Per-tab display state, provided by PanelViewController on configure.
    struct TabInfo {
        var title: String
        var lock: TabLockMode = .none
        /// Whether "Lock Tab and Folder" can capture a folder right now
        /// (false on remote/search listings — the item is disabled there).
        var folderLockable = true
    }

    var onSelect: ((Int) -> Void)?
    var onClose: ((Int) -> Void)?
    var onNewTab: (() -> Void)?
    var onCloseOthers: ((Int) -> Void)?
    var onCloseRight: ((Int) -> Void)?
    var onToggleLock: ((Int) -> Void)?
    var onToggleFolderLock: ((Int) -> Void)?
    var onMoveTab: ((PanelSide, Int, Int) -> Void)?

    private let stack = NSStackView()
    private let newTabButton = NSButton()

    // Last configuration, so the tabs can be rebuilt (re-resolving their
    // appearance-dependent pill colors) when the effective appearance changes.
    private var lastTabs: [TabInfo] = []
    private var lastActive = 0
    private var dropInsertionIndex: Int?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        applyAppearanceColors()
        stack.orientation = .horizontal
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 2, left: 4, bottom: 2, right: 4)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        registerForDraggedTypes([Self.tabPasteboardType])
        newTabButton.title = "+"
        newTabButton.font = .systemFont(ofSize: 15, weight: .medium)
        newTabButton.bezelStyle = .texturedRounded
        newTabButton.toolTip = tr("New Tab")
        newTabButton.target = self
        newTabButton.action = #selector(newTabClicked)
        newTabButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(newTabButton)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: newTabButton.leadingAnchor, constant: -2),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.heightAnchor.constraint(equalTo: heightAnchor, constant: -4),

            newTabButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            newTabButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            newTabButton.widthAnchor.constraint(equalToConstant: 22),
            newTabButton.heightAnchor.constraint(equalToConstant: 20),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyAppearanceColors()
        // Rebuild the tab pills so their snapshotted cgColor backgrounds
        // re-resolve against the new appearance.
        if !lastTabs.isEmpty {
            configure(tabs: lastTabs, active: lastActive)
        }
    }

    private func applyAppearanceColors() {
        effectiveAppearance.performAsCurrentDrawingAppearanceCompatibly {
            layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        }
    }

    func configure(tabs: [TabInfo], active: Int) {
        lastTabs = tabs
        lastActive = active
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (i, info) in tabs.enumerated() {
            stack.addArrangedSubview(makeTab(info: info, index: i, active: i == active))
        }
        needsDisplay = true
    }

    func relocalize() {
        newTabButton.toolTip = tr("New Tab")
    }

    private func makeTab(info: TabInfo, index: Int, active: Bool) -> NSView {
        let tab = NSView()
        tab.wantsLayer = true
        tab.layer?.cornerRadius = 4
        effectiveAppearance.performAsCurrentDrawingAppearanceCompatibly {
            tab.layer?.backgroundColor = (active
                ? NSColor.selectedContentBackgroundColor.withAlphaComponent(0.30)
                : NSColor.controlColor).cgColor
        }
        tab.translatesAutoresizingMaskIntoConstraints = false

        // Right-clicking anywhere on the pill pops the context menu. Assign the
        // menu to the pill AND its child buttons: an NSButton consumes its own
        // rightMouseDown (it doesn't forward up the responder chain), so the menu
        // must live on every view the click can land on.
        let menu = buildMenu(forIndex: index, info: info)
        tab.menu = menu

        // Locked tabs show a 🔒 prefix and NO close button (full protection).
        let label = TabDragButton(title: info.lock.isLocked ? "🔒 " + info.title : info.title,
                                  target: self, action: #selector(tabClicked(_:)))
        label.tag = index
        label.dragPayload = Self.dragPayload(side: ownerSide, index: index)
        label.isBordered = false
        label.font = .systemFont(ofSize: 11, weight: active ? .semibold : .regular)
        label.contentTintColor = .labelColor
        label.translatesAutoresizingMaskIntoConstraints = false
        label.menu = menu
        tab.addSubview(label)

        var constraints = [
            label.leadingAnchor.constraint(equalTo: tab.leadingAnchor, constant: 8),
            label.centerYAnchor.constraint(equalTo: tab.centerYAnchor),
            tab.heightAnchor.constraint(equalToConstant: 20),
            label.widthAnchor.constraint(lessThanOrEqualToConstant: 160),
        ]
        if info.lock.isLocked {
            constraints.append(label.trailingAnchor.constraint(equalTo: tab.trailingAnchor, constant: -8))
        } else {
            let close = NSButton(title: "✕", target: self, action: #selector(closeClicked(_:)))
            close.tag = index
            close.isBordered = false
            close.font = .systemFont(ofSize: 9)
            close.contentTintColor = .secondaryLabelColor
            close.translatesAutoresizingMaskIntoConstraints = false
            close.menu = menu
            tab.addSubview(close)
            constraints.append(contentsOf: [
                close.leadingAnchor.constraint(equalTo: label.trailingAnchor, constant: 2),
                close.trailingAnchor.constraint(equalTo: tab.trailingAnchor, constant: -6),
                close.centerYAnchor.constraint(equalTo: tab.centerYAnchor),
            ])
        }
        NSLayoutConstraint.activate(constraints)
        return tab
    }

    /// The owner sets this before configuring tabs so a drag carries its source panel.
    var ownerSide: PanelSide = .left

    private static func dragPayload(side: PanelSide, index: Int) -> String {
        let sideName = side == .left ? "left" : "right"
        return "\(sideName):\(index):\(UUID().uuidString)"
    }

    private func parseDragPayload(_ sender: NSDraggingInfo) -> (PanelSide, Int)? {
        guard let value = sender.draggingPasteboard.string(forType: Self.tabPasteboardType) else { return nil }
        let parts = value.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 3, UUID(uuidString: String(parts[2])) != nil,
              let index = Int(parts[1]) else { return nil }
        switch parts[0] {
        case "left": return (.left, index)
        case "right": return (.right, index)
        default: return nil
        }
    }

    private func insertionIndex(atWindowPoint point: NSPoint) -> Int {
        let x = convert(point, from: nil).x
        for (index, tab) in stack.arrangedSubviews.enumerated() where x < tab.frame.midX {
            return index
        }
        return stack.arrangedSubviews.count
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let index = dropInsertionIndex else { return }
        let tabs = stack.arrangedSubviews
        let x: CGFloat
        if index < tabs.count {
            x = tabs[index].frame.minX - 1
        } else if let last = tabs.last {
            x = last.frame.maxX + 1
        } else {
            return
        }
        NSColor.controlAccentColor.setFill()
        NSBezierPath(roundedRect: NSRect(x: x, y: 4, width: 2, height: bounds.height - 8),
                     xRadius: 1, yRadius: 1).fill()
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard parseDragPayload(sender) != nil, onMoveTab != nil else { return [] }
        dropInsertionIndex = insertionIndex(atWindowPoint: sender.draggingLocation)
        needsDisplay = true
        return .move
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard parseDragPayload(sender) != nil, onMoveTab != nil else { return [] }
        let index = insertionIndex(atWindowPoint: sender.draggingLocation)
        if dropInsertionIndex != index {
            dropInsertionIndex = index
            needsDisplay = true
        }
        return .move
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        dropInsertionIndex = nil
        needsDisplay = true
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        parseDragPayload(sender) != nil && onMoveTab != nil
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        defer {
            dropInsertionIndex = nil
            needsDisplay = true
        }
        guard let (sourceSide, sourceIndex) = parseDragPayload(sender), let onMoveTab else { return false }
        onMoveTab(sourceSide, sourceIndex, insertionIndex(atWindowPoint: sender.draggingLocation))
        return true
    }

    // MARK: Context menu

    private func buildMenu(forIndex index: Int, info: TabInfo) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false           // else the valid target-action re-enables "Close"
        addItem(menu, tr("New Tab")) { [weak self] in self?.onNewTab?() }
        let closeItem = addItem(menu, tr("Close")) { [weak self] in self?.onClose?(index) }
        closeItem.isEnabled = !info.lock.isLocked   // locked tab: Close disabled (full protection)
        menu.addItem(.separator())
        addItem(menu, tr("Close Others")) { [weak self] in self?.onCloseOthers?(index) }
        addItem(menu, tr("Close Tabs to the Right")) { [weak self] in self?.onCloseRight?(index) }
        menu.addItem(.separator())
        // Two checkmark toggles: the ✓ shows the current mode, clicking the
        // checked item unlocks, clicking the other item switches modes.
        let plain = addItem(menu, tr("Lock Tab")) { [weak self] in self?.onToggleLock?(index) }
        plain.state = info.lock == .plain ? .on : .off
        let folder = addItem(menu, tr("Lock Tab and Folder")) { [weak self] in self?.onToggleFolderLock?(index) }
        folder.state = info.lock == .folder ? .on : .off
        folder.isEnabled = info.folderLockable || info.lock == .folder
        return menu
    }

    @discardableResult
    private func addItem(_ menu: NSMenu, _ title: String, _ action: @escaping () -> Void) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(menuFired(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = action
        menu.addItem(item)
        return item
    }

    @objc private func menuFired(_ sender: NSMenuItem) {
        (sender.representedObject as? () -> Void)?()
    }

    @objc private func tabClicked(_ sender: NSButton) { onSelect?(sender.tag) }
    @objc private func closeClicked(_ sender: NSButton) { onClose?(sender.tag) }
    @objc private func newTabClicked() { onNewTab?() }
}

/// Keeps normal button clicks while starting a local move drag after the pointer
/// has moved far enough to distinguish it from selecting the tab.
private final class TabDragButton: NSButton, NSDraggingSource {
    var dragPayload: String?

    override func mouseDown(with event: NSEvent) {
        let start = event.locationInWindow
        while let next = window?.nextEvent(matching: [.leftMouseUp, .leftMouseDragged],
                                           until: .distantFuture, inMode: .eventTracking,
                                           dequeue: true) {
            switch next.type {
            case .leftMouseDragged:
                let point = next.locationInWindow
                let dx = point.x - start.x
                let dy = point.y - start.y
                if dx * dx + dy * dy > 16 {
                    beginTabDrag(with: next)
                    return
                }
            case .leftMouseUp:
                if bounds.contains(convert(next.locationInWindow, from: nil)),
                   let action = action {
                    NSApp.sendAction(action, to: target, from: self)
                }
                return
            default:
                break
            }
        }
    }

    private func beginTabDrag(with event: NSEvent) {
        guard let dragPayload else { return }
        let writer = NSPasteboardItem()
        writer.setString(dragPayload, forType: TabBarView.tabPasteboardType)
        let item = NSDraggingItem(pasteboardWriter: writer)
        item.setDraggingFrame(bounds, contents: nil)
        beginDraggingSession(with: [item], event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession,
                         sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        .move
    }

    func ignoreModifierKeys(for session: NSDraggingSession) -> Bool { true }
}
