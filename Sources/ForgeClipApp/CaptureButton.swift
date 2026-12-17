import AppKit

/// Fixed-size native button with a hover treatment that doesn't activate the app.
@MainActor
final class CaptureButton: NSButton {
    static let accent = NSColor(srgbRed: 99 / 255, green: 102 / 255, blue: 241 / 255, alpha: 1)
    var selectedTool = false { didSet { needsDisplay = true } }
    var primary = false
    var swatch: NSColor? { didSet { needsDisplay = true } }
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
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6)
        if selectedTool {
            Self.accent.withAlphaComponent(hot ? 0.32 : 0.2).setFill()
            shape.fill()
            NSColor(srgbRed: 0.51, green: 0.55, blue: 0.97, alpha: 1).setStroke()
            shape.stroke()
        } else if primary || hot {
            (primary ? Self.accent : NSColor.white.withAlphaComponent(0.11)).setFill()
            shape.fill()
        }
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        if let swatch {
            NSColor.white.withAlphaComponent(0.9).setFill()
            NSBezierPath(ovalIn: CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 16)).fill()
            swatch.setFill()
            NSBezierPath(ovalIn: CGRect(x: center.x - 6.5, y: center.y - 6.5, width: 13, height: 13)).fill()
            return
        }
        if primary {
            let label = NSAttributedString(
                string: "复制  ↩",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.white,
                ])
            label.draw(at: CGPoint(x: center.x - label.size().width / 2, y: center.y - label.size().height / 2))
        } else if let image {
            let rect = CGRect(
                x: center.x - image.size.width / 2, y: center.y - image.size.height / 2,
                width: image.size.width, height: image.size.height)
            image.draw(
                in: rect, from: .zero, operation: .sourceOver, fraction: isEnabled ? 1 : 0.60, respectFlipped: true,
                hints: nil)
        }
    }
}
