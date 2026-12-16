import AppKit

/// Passive panels never request keyboard focus, including on first click or when restored.
@MainActor
final class PassivePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(frame: CGRect) {
        super.init(
            contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isRestorable = false
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
        hidesOnDeactivate = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
    }
}

@MainActor
final class DesktopPins {
    private(set) var panels: [PassivePanel] = []
    private(set) var hidden = false
    var output: ((CGImage, CaptureOutput) -> Void)?
    var edit: ((CGImage) -> Void)?

    func add(_ image: CGImage, at position: CGPoint? = nil, scale: CGFloat = 1) {
        let location = position ?? NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(location) }) ?? NSScreen.main else {
            return
        }
        let area = screen.visibleFrame
        let native = CGSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
        let fit = min(1, area.width * 0.82 / native.width, area.height * 0.82 / native.height)
        let size = CGSize(width: native.width * fit, height: native.height * fit)
        let panel = PassivePanel(frame: Self.centered(size, at: location, in: area))
        let view = PinSurface(frame: CGRect(origin: .zero, size: size))
        view.wantsLayer = true
        view.layer?.contents = image
        view.layer?.contentsGravity = .resizeAspect
        view.layer?.minificationFilter = .trilinear
        view.image = image
        view.native = native
        view.owner = self
        panel.contentView = view
        panels.append(panel)
        if hidden { toggle() } else { panel.orderFrontRegardless() }
    }

    static func centered(_ size: CGSize, at center: CGPoint, in frame: CGRect) -> CGRect {
        let origin = CGPoint(
            x: max(frame.minX, min(frame.maxX - size.width, center.x - size.width / 2)),
            y: max(frame.minY, min(frame.maxY - size.height, center.y - size.height / 2)))
        return CGRect(origin: origin, size: size)
    }

    func close(_ panel: NSWindow?) {
        guard let panel else { return }
        panel.orderOut(nil)
        panels.removeAll { $0 === panel }
        if panels.isEmpty { hidden = false }
    }

    func closeAll() {
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
        hidden = false
    }

    func toggle() {
        guard !panels.isEmpty else { return }
        hidden.toggle()
        for panel in panels {
            if hidden { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
        }
    }
}

@MainActor
private final class PinSurface: NSView {
    weak var owner: DesktopPins?
    var image: CGImage?
    var native = CGSize.zero
    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount > 1 {
            owner?.close(window)
            return
        }
        if event.modifierFlags.contains(.control) {
            rightMouseDown(with: event)
            return
        }
        window?.performDrag(with: event)
    }

    override func magnify(with event: NSEvent) { zoom(by: max(0.1, 1 + event.magnification)) }

    override func scrollWheel(with event: NSEvent) {
        guard event.momentumPhase.isEmpty else { return }
        let dy = event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 0.008 : 0.08)
        if event.modifierFlags.contains(.option), let window {
            window.alphaValue = min(1, max(0.15, window.alphaValue + dy))
        } else {
            zoom(by: exp(min(0.3, max(-0.3, dy))))
        }
    }

    private func zoom(by factor: CGFloat) {
        guard let window, let area = window.screen?.visibleFrame else { return }
        let r = window.frame
        let s = min(
            area.width / native.width, area.height / native.height,
            max(32 / max(native.width, native.height), r.width / native.width * factor))
        window.setFrame(
            DesktopPins.centered(
                CGSize(width: native.width * s, height: native.height * s),
                at: CGPoint(x: r.midX, y: r.midY), in: area), display: true)
    }

    override func rightMouseDown(with event: NSEvent) {
        let menu = NSMenu()
        for (i, name) in [
            "复制图片", "另存到截图目录", "重新标注", "", "缩小至 50%", "原始尺寸", "放大至 200%", "", "透明度 30%", "透明度 60%", "完全不透明", "",
            "隐藏全部贴图", "关闭这张贴图", "关闭全部贴图",
        ].enumerated() {
            if name.isEmpty {
                menu.addItem(.separator())
                continue
            }
            let item = menu.addItem(withTitle: name, action: #selector(run(_:)), keyEquivalent: "")
            item.target = self
            item.tag = i
        }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    @objc private func run(_ item: NSMenuItem) {
        guard let image, let window else { return }
        switch item.tag {
        case 0: owner?.output?(image, .copy)
        case 1: owner?.output?(image, .save)
        case 2: owner?.edit?(image)
        case 4...6: zoom(by: [0.5, 1, 2][item.tag - 4] * native.width / window.frame.width)
        case 8...10: window.alphaValue = [0.3, 0.6, 1][item.tag - 8]
        case 12: owner?.toggle()
        case 13: owner?.close(window)
        case 14: owner?.closeAll()
        default: break
        }
    }
}

@MainActor
final class CaptureNotice {
    private var panel: PassivePanel?
    private var timeout: Task<Void, Never>?
    func show(_ message: String) {
        dismiss()
        guard
            let area = (NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main)?
                .visibleFrame
        else { return }
        let text = NSTextField(labelWithString: message)
        text.font = .systemFont(ofSize: 13, weight: .medium)
        text.textColor = .white
        text.sizeToFit()
        let r = CGRect(
            x: area.midX - text.frame.width / 2 - 16, y: area.minY + 58, width: text.frame.width + 32, height: 40)
        let p = PassivePanel(frame: r)
        let box = NSView(frame: CGRect(origin: .zero, size: r.size))
        box.wantsLayer = true
        box.layer?.backgroundColor = NSColor(white: 0.1, alpha: 0.94).cgColor
        box.layer?.cornerRadius = 12
        text.setFrameOrigin(CGPoint(x: 16, y: (40 - text.frame.height) / 2))
        box.addSubview(text)
        p.contentView = box
        p.ignoresMouseEvents = true
        p.orderFrontRegardless()
        panel = p
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            if !Task.isCancelled { self?.dismiss() }
        }
    }
    func dismiss() {
        timeout?.cancel()
        panel?.orderOut(nil)
        panel = nil
    }
}
