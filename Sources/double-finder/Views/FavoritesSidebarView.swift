import AppKit

private struct FavoritesSidebarGroup {
    let name: String
    let items: [FavoriteItem]
}

private final class FavoritesSidebarEntry: NSObject {
    enum Content {
        case group(FavoritesSidebarGroup)
        case favorite(FavoriteItem)
    }

    let content: Content

    init(_ content: Content) {
        self.content = content
        super.init()
    }
}

/// A persistent navigation column for the user's folder favorites.
final class FavoritesSidebarView: NSView {
    private static let dragType = NSPasteboard.PasteboardType("com.doublefinder.favorites-sidebar-row")

    var onSelect: ((String) -> Void)?
    var onCollapse: (() -> Void)?
    var onAddCurrentFolder: (() -> Void)?

    private let titleLabel = NSTextField(labelWithString: "")
    private let collapseButton = NSButton()
    private let addButton = NSButton()
    private let scrollView = NSScrollView()
    private let outlineView = NSOutlineView()
    private let emptyLabel = NSTextField(labelWithString: "")
    private var entries: [FavoritesSidebarEntry] = []

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupUI()
        NotificationCenter.default.addObserver(self, selector: #selector(favoritesChanged),
                                               name: .favoritesDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(languageChanged),
                                               name: .localizerDidChange, object: nil)
        reloadFavorites()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    deinit { NotificationCenter.default.removeObserver(self) }

    private func setupUI() {
        wantsLayer = true
        applyAppearanceColors()

        titleLabel.stringValue = tr("Favorites")
        titleLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        collapseButton.isBordered = false
        collapseButton.bezelStyle = .inline
        collapseButton.title = "‹"
        collapseButton.font = .systemFont(ofSize: 20)
        collapseButton.toolTip = tr("Collapse Favorites Sidebar")
        collapseButton.target = self
        collapseButton.action = #selector(collapse)
        collapseButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(collapseButton)

        addButton.title = "+"
        addButton.font = .systemFont(ofSize: 15, weight: .medium)
        addButton.isBordered = false
        addButton.bezelStyle = .inline
        addButton.toolTip = tr("Add Current Folder")
        addButton.target = self
        addButton.action = #selector(addCurrentFolder)
        addButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(addButton)

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("favorite"))
        column.title = tr("Favorites")
        outlineView.addTableColumn(column)
        outlineView.outlineTableColumn = column
        outlineView.headerView = nil
        outlineView.rowHeight = 24
        outlineView.font = .systemFont(ofSize: 12)
        outlineView.allowsMultipleSelection = false
        outlineView.dataSource = self
        outlineView.delegate = self
        outlineView.autoresizesOutlineColumn = true
        outlineView.registerForDraggedTypes([Self.dragType])
        outlineView.setDraggingSourceOperationMask(.move, forLocal: true)

        scrollView.hasVerticalScroller = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        scrollView.documentView = outlineView
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)

        emptyLabel.stringValue = tr("No favorites yet")
        emptyLabel.font = .systemFont(ofSize: 11)
        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.alignment = .center
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            titleLabel.centerYAnchor.constraint(equalTo: collapseButton.centerYAnchor),

            collapseButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            collapseButton.topAnchor.constraint(equalTo: topAnchor, constant: 5),
            collapseButton.widthAnchor.constraint(equalToConstant: 22),
            collapseButton.heightAnchor.constraint(equalToConstant: 22),

            addButton.trailingAnchor.constraint(equalTo: collapseButton.leadingAnchor, constant: -2),
            addButton.centerYAnchor.constraint(equalTo: collapseButton.centerYAnchor),
            addButton.widthAnchor.constraint(equalToConstant: 22),
            addButton.heightAnchor.constraint(equalToConstant: 22),

            scrollView.topAnchor.constraint(equalTo: collapseButton.bottomAnchor, constant: 4),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -5),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: scrollView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: scrollView.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: scrollView.leadingAnchor, constant: 8),
            emptyLabel.trailingAnchor.constraint(lessThanOrEqualTo: scrollView.trailingAnchor, constant: -8),
        ])
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyAppearanceColors()
    }

    private func applyAppearanceColors() {
        effectiveAppearance.performAsCurrentDrawingAppearanceCompatibly {
            layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        }
    }

    func relocalize() {
        titleLabel.stringValue = tr("Favorites")
        collapseButton.toolTip = tr("Collapse Favorites Sidebar")
        addButton.toolTip = tr("Add Current Folder")
        emptyLabel.stringValue = tr("No favorites yet")
        outlineView.tableColumns.first?.title = tr("Favorites")
        outlineView.reloadData()
    }

    @objc private func favoritesChanged() { reloadFavorites() }
    @objc private func languageChanged() { relocalize() }
    @objc private func collapse() { onCollapse?() }
    @objc private func addCurrentFolder() { onAddCurrentFolder?() }

    private func reloadFavorites() {
        let grouped = Favorites.grouped()
        entries = grouped.top.map { FavoritesSidebarEntry(.favorite($0)) }
            + grouped.groups.map { FavoritesSidebarEntry(.group(FavoritesSidebarGroup(name: $0.name, items: $0.items))) }
        outlineView.reloadData()
        for entry in entries {
            if case .group = entry.content { outlineView.expandItem(entry) }
        }
        emptyLabel.isHidden = !entries.isEmpty
        scrollView.isHidden = entries.isEmpty
    }
}

extension FavoritesSidebarView: NSOutlineViewDataSource {
    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        guard let entry = item as? FavoritesSidebarEntry else { return entries.count }
        if case .group(let group) = entry.content { return group.items.count }
        return 0
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        if let entry = item as? FavoritesSidebarEntry,
           case .group(let group) = entry.content {
            return FavoritesSidebarEntry(.favorite(group.items[index]))
        }
        return entries[index]
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        guard let entry = item as? FavoritesSidebarEntry else { return false }
        if case .group = entry.content { return true }
        return false
    }

    func outlineView(_ outlineView: NSOutlineView, pasteboardWriterForItem item: Any) -> NSPasteboardWriting? {
        guard let entry = item as? FavoritesSidebarEntry else { return nil }
        let payload: [String: String]
        switch entry.content {
        case .favorite(let favorite):
            payload = ["kind": "favorite", "value": favorite.path]
        case .group(let group):
            payload = ["kind": "group", "value": group.name]
        }

        let pasteboardItem = NSPasteboardItem()
        pasteboardItem.setPropertyList(payload, forType: Self.dragType)
        return pasteboardItem
    }

    func outlineView(_ outlineView: NSOutlineView, validateDrop info: NSDraggingInfo,
                     proposedItem item: Any?, proposedChildIndex index: Int) -> NSDragOperation {
        guard index >= 0, let payload = dragPayload(from: info.draggingPasteboard) else { return [] }

        switch payload.kind {
        case "favorite":
            guard let moving = Favorites.items().first(where: { $0.path == payload.value }) else { return [] }
            let targetGroup: String
            let siblingCount: Int
            if let parent = item as? FavoritesSidebarEntry {
                switch parent.content {
                case .group(let group):
                    targetGroup = group.name
                    siblingCount = group.items.count
                case .favorite(let favorite):
                    targetGroup = favorite.group
                    siblingCount = Favorites.items().filter { $0.group == targetGroup }.count
                }
            } else {
                targetGroup = ""
                siblingCount = Favorites.grouped().top.count
            }
            guard moving.group == targetGroup, index <= siblingCount else { return [] }

        case "group":
            guard item == nil else { return [] }
            let grouped = Favorites.grouped()
            let groupIndex = index - grouped.top.count
            guard grouped.groups.contains(where: { $0.name == payload.value }),
                  groupIndex >= 0, groupIndex <= grouped.groups.count else { return [] }

        default:
            return []
        }

        outlineView.setDropItem(item, dropChildIndex: index)
        return .move
    }

    func outlineView(_ outlineView: NSOutlineView, acceptDrop info: NSDraggingInfo,
                     item: Any?, childIndex index: Int) -> Bool {
        guard index >= 0, let payload = dragPayload(from: info.draggingPasteboard) else { return false }
        switch payload.kind {
        case "favorite":
            guard let moving = Favorites.items().first(where: { $0.path == payload.value }) else { return false }
            let targetIndex: Int
            let group: String
            if let parent = item as? FavoritesSidebarEntry,
               case .group(let targetGroup) = parent.content {
                group = targetGroup.name
                targetIndex = index
            } else if let parent = item as? FavoritesSidebarEntry,
                      case .favorite(let targetFavorite) = parent.content {
                group = targetFavorite.group
                targetIndex = index
            } else {
                group = ""
                targetIndex = index
            }
            guard moving.group == group else { return false }
            return Favorites.moveFavorite(path: moving.path, inGroup: group, to: targetIndex)
        case "group":
            guard item == nil else { return false }
            let topCount = Favorites.grouped().top.count
            return Favorites.moveGroup(payload.value, to: index - topCount)
        default:
            return false
        }
    }

    private func dragPayload(from pasteboard: NSPasteboard) -> (kind: String, value: String)? {
        guard let payload = pasteboard.propertyList(forType: Self.dragType) as? [String: String],
              let kind = payload["kind"], let value = payload["value"] else { return nil }
        return (kind, value)
    }
}

extension FavoritesSidebarView: NSOutlineViewDelegate {
    func outlineView(_ outlineView: NSOutlineView, shouldSelectItem item: Any) -> Bool {
        guard let entry = item as? FavoritesSidebarEntry else { return false }
        if case .favorite = entry.content { return true }
        return false
    }

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let entry = item as? FavoritesSidebarEntry else { return nil }
        let id = NSUserInterfaceItemIdentifier("favoriteCell")
        let cell = outlineView.makeView(withIdentifier: id, owner: nil) as? NSTableCellView ?? {
            let view = NSTableCellView()
            view.identifier = id
            let image = NSImageView()
            image.translatesAutoresizingMaskIntoConstraints = false
            let title = NSTextField(labelWithString: "")
            title.translatesAutoresizingMaskIntoConstraints = false
            title.lineBreakMode = .byTruncatingTail
            view.addSubview(image)
            view.addSubview(title)
            view.imageView = image
            view.textField = title
            NSLayoutConstraint.activate([
                image.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 2),
                image.centerYAnchor.constraint(equalTo: view.centerYAnchor),
                image.widthAnchor.constraint(equalToConstant: 16),
                image.heightAnchor.constraint(equalToConstant: 16),
                title.leadingAnchor.constraint(equalTo: image.trailingAnchor, constant: 5),
                title.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -3),
                title.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            ])
            return view
        }()

        switch entry.content {
        case .group(let group):
            cell.textField?.stringValue = group.name
            cell.textField?.font = .systemFont(ofSize: 12, weight: .semibold)
            cell.imageView?.image = nil
            cell.toolTip = group.name
        case .favorite(let favorite):
            cell.textField?.stringValue = favorite.displayName
            cell.textField?.font = .systemFont(ofSize: 12)
            cell.imageView?.image = CompatSymbol.image(named: "folder", accessibilityDescription: nil)
            cell.imageView?.contentTintColor = .systemBlue
            cell.toolTip = favorite.path
        }
        return cell
    }

    func outlineViewSelectionDidChange(_ notification: Notification) {
        let row = outlineView.selectedRow
        guard row >= 0,
              let entry = outlineView.item(atRow: row) as? FavoritesSidebarEntry,
              case .favorite(let favorite) = entry.content else { return }
        onSelect?(favorite.path)
    }
}
