import AppKit

/// Fixed-size native button with a hover treatment that doesn't activate the app.
@MainActor
final class CaptureButton: NSButton {
    static let mint = NSColor(srgbRed: 0.36, green: 0.92, blue: 0.80, alpha: 1)
    static let ink = NSColor(srgbRed: 0.04, green: 0.16, blue: 0.16, alpha: 1)
    var selectedTool = false { didSet { needsDisplay = true } }
    var primary = false
    var swatch: NSColor? { didSet { needsDisplay = true } }
    var weight: CGFloat? { didSet { needsDisplay = true } }
    private var hovering = false
    private var tracking: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
        hovering = false
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        needsDisplay = true
    }
    override func mouseExited(with event: NSEvent) {
        hovering = false
        needsDisplay = true
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .arrow) }

    override func draw(_ dirtyRect: NSRect) {
        let hot = isEnabled && (hovering || isHighlighted)
        let tint =
            primary
            ? Self.ink : selectedTool ? Self.mint : NSColor.white.withAlphaComponent(isEnabled ? 0.93 : 0.32)
        if primary || selectedTool || hot {
            let fill =
                primary
                ? Self.mint.withAlphaComponent(isHighlighted ? 0.7 : 1)
                : selectedTool
                    ? Self.mint.withAlphaComponent(hot ? 0.27 : 0.17)
                    : NSColor.white.withAlphaComponent(isHighlighted ? 0.19 : 0.10)
            fill.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 8, yRadius: 8).fill()
        }
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        if let swatch {
            NSColor.white.withAlphaComponent(0.9).setFill()
            NSBezierPath(ovalIn: CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 16)).fill()
            swatch.setFill()
            NSBezierPath(ovalIn: CGRect(x: center.x - 6.5, y: center.y - 6.5, width: 13, height: 13)).fill()
            return
        }
        if let weight {
            tint.setFill()
            NSBezierPath(
                roundedRect: CGRect(x: center.x - 8, y: center.y - weight / 2, width: 16, height: weight),
                xRadius: weight / 2, yRadius: weight / 2
            ).fill()
            return
        }
        if primary {
            let label = NSAttributedString(
                string: "复制",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: tint,
                ])
            label.draw(at: CGPoint(x: center.x - 22, y: center.y - label.size().height / 2))
        }
        guard let image else { return }
        let config = NSImage.SymbolConfiguration(pointSize: primary ? 12 : 14, weight: .medium)
            .applying(.init(paletteColors: [tint]))
        let icon = image.withSymbolConfiguration(config) ?? image
        let rect = CGRect(
            x: (primary ? center.x + 14 : center.x) - icon.size.width / 2,
            y: center.y - icon.size.height / 2, width: icon.size.width, height: icon.size.height)
        icon.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }
}
