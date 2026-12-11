import AppKit

/// A draggable separator between the navigation sidebar and the file panels.
final class SidebarResizeHandle: NSView {
    static let handleWidth: CGFloat = 6

    var currentWidth: CGFloat = AppSettings.defaultNavigationSidebarWidth
    var onWidthChanged: ((CGFloat) -> Void)?

    private var dragStartX: CGFloat?
    private var dragStartWidth: CGFloat = AppSettings.defaultNavigationSidebarWidth

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .resizeLeftRight)
    }

    override func mouseDown(with event: NSEvent) {
        dragStartX = event.locationInWindow.x
        dragStartWidth = currentWidth
    }

    override func mouseDragged(with event: NSEvent) {
        guard let dragStartX = dragStartX else { return }
        let proposed = dragStartWidth + (event.locationInWindow.x - dragStartX)
        let width = min(max(proposed, AppSettings.minimumNavigationSidebarWidth),
                        AppSettings.maximumNavigationSidebarWidth)
        guard width != currentWidth else { return }
        currentWidth = width
        onWidthChanged?(width)
    }

    override func mouseUp(with event: NSEvent) {
        dragStartX = nil
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.separatorColor.setFill()
        NSBezierPath(rect: NSRect(x: bounds.midX - 0.5, y: bounds.minY,
                                  width: 1, height: bounds.height)).fill()
    }
}
