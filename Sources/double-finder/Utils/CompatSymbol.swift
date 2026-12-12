import AppKit

/// Uses SF Symbols where available and an AppKit or text fallback on macOS 10.15.
/// SF Symbols first shipped with macOS 11, so app UI must not call NSImage's
/// symbol APIs unconditionally when the deployment target is Catalina.
enum CompatSymbol {
    static func image(named name: String,
                      accessibilityDescription: String? = nil,
                      pointSize: CGFloat? = nil,
                      weight: NSFont.Weight = .regular,
                      paletteColors: [NSColor]? = nil) -> NSImage? {
        if #available(macOS 11.0, *) {
            guard var image = NSImage(systemSymbolName: name,
                                      accessibilityDescription: accessibilityDescription) else {
                return fallback(named: name, description: accessibilityDescription, pointSize: pointSize)
            }
            if let pointSize = pointSize {
                let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
                image = image.withSymbolConfiguration(configuration) ?? image
            }
            if #available(macOS 12.0, *), let paletteColors = paletteColors {
                let configuration = NSImage.SymbolConfiguration(paletteColors: paletteColors)
                image = image.withSymbolConfiguration(configuration) ?? image
            }
            return image
        }
        return fallback(named: name, description: accessibilityDescription, pointSize: pointSize)
    }

    private static func fallback(named name: String, description: String?, pointSize: CGFloat?) -> NSImage {
        let legacyName: NSImage.Name?
        switch name {
        case "folder": legacyName = NSImage.folderName
        case "internaldrive": legacyName = NSImage.computerName
        case "bookmark": legacyName = NSImage.bookmarksTemplateName
        case "chevron.right": legacyName = NSImage.goRightTemplateName
        case "plus": legacyName = NSImage.addTemplateName
        case "minus": legacyName = NSImage.removeTemplateName
        case "gearshape": legacyName = NSImage.advancedName
        default: legacyName = nil
        }

        if let legacyName = legacyName, let image = NSImage(named: legacyName) {
            if let pointSize = pointSize { image.size = NSSize(width: pointSize, height: pointSize) }
            image.isTemplate = true
            image.accessibilityDescription = description
            return image
        }

        let size = pointSize ?? 16
        let glyph = legacyGlyph(for: name)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size * 0.9),
            .foregroundColor: NSColor.labelColor
        ]
        let text = NSAttributedString(string: glyph, attributes: attributes)
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            let textSize = text.size()
            text.draw(at: NSPoint(x: rect.midX - textSize.width / 2,
                                  y: rect.midY - textSize.height / 2))
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = description
        return image
    }

    private static func legacyGlyph(for name: String) -> String {
        switch name {
        case "chevron.up": return "⌃"
        case "chevron.down": return "⌄"
        case "doc.text": return "▤"
        case "eject": return "⏏"
        case "music.note": return "♫"
        case "speaker.wave.2.fill": return "◖"
        case "pause.fill": return "Ⅱ"
        case "play.fill": return "▶"
        case "xmark.circle.fill": return "×"
        case "puzzlepiece.extension": return "⌘"
        case "internaldrive": return "▣"
        case "bookmark": return "◆"
        case "questionmark": return "?"
        default: return "•"
        }
    }
}
