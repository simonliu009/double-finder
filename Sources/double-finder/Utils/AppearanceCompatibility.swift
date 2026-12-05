import AppKit

extension NSAppearance {
    /// Runs drawing with this appearance on Catalina as well as macOS 11+.
    func performAsCurrentDrawingAppearanceCompatibly(_ body: () -> Void) {
        if #available(macOS 11.0, *) {
            performAsCurrentDrawingAppearance(body)
        } else {
            let previous = NSAppearance.current
            NSAppearance.current = self
            defer { NSAppearance.current = previous }
            body()
        }
    }
}
