import AppKit

enum CaptureOutput { case copy, save, both, pin }

@MainActor
final class CapturePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    weak var editor: CaptureEditor?
    override func cancelOperation(_ sender: Any?) { editor?.cancel() }
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 53 {
            cancelOperation(nil)
            return
        }
        super.sendEvent(event)
    }
}

@MainActor
final class CaptureEditor: NSView, NSTextFieldDelegate {
    private(set) var snapshot: CaptureFrame?
    private let canvas: CGRect
    private let scale: CGFloat
    private let live: Bool
    private let pixels = CALayer()
    private var requested: CGRect?
    private var queued: CaptureOutput?
    var frameRequested: ((CGRect) -> Void)?
    private let previous: CGRect?
    private let windows: [(CGRect, CGWindowID)]
    private let toolbar = NSStackView()
    private var toolButtons = [CaptureButton]()
    private var styleDivider = NSView()
    private var historyDivider = NSView()
    private var colorButton = CaptureButton()
    private var widthButton = CaptureButton()
    private var undoButton = CaptureButton()
    private var redoButton = CaptureButton()
    private var clearButton = CaptureButton()
    private let colors: [NSColor] = [
        .systemRed, .systemOrange, .systemYellow, .systemGreen, .systemBlue, .white, .black,
    ]
    private var colorIndex = 0
    private var width: CGFloat = 3
    private var tool: CaptureTool = .select
    private var editing: NSTextField?
    private var marks = [CaptureMark]()
    private var redo = [CaptureMark]()
    private var draft: CaptureMark?
    private var hover: CGRect?
    private var origin = CGPoint.zero
    private var dragRect = CGRect.zero
    private var drag: Drag?
    private enum Drag {
        case new, move
        case resize(CGPoint, Int)
        case mark
    }
    private(set) var selection: CGRect?
    var completed: ((CGRect, [CaptureMark], CaptureOutput) -> Void)?
    var cancelled: (() -> Void)?
    var choseWindow: ((CGWindowID) -> Void)?
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    init(snapshot: CaptureFrame, selected: CGRect?, previous: CGRect?, windows: [(CGRect, CGWindowID)]) {
        self.live = false
        self.canvas = snapshot.bounds
        self.scale = snapshot.scale
        self.snapshot = snapshot
        self.selection = selected
        self.previous = previous
        self.windows = windows
        super.init(frame: snapshot.bounds)
        makeToolbar()
        updateToolbar()
    }

    init(liveSize: CGSize, scale: CGFloat, selected: CGRect?, previous: CGRect?, windows: [(CGRect, CGWindowID)]) {
        self.live = true
        self.canvas = CGRect(origin: .zero, size: liveSize)
        self.scale = scale
        self.selection = selected
        self.previous = previous
        self.windows = windows
        super.init(frame: CGRect(origin: .zero, size: liveSize))
        makeToolbar()
        updateToolbar()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func display(_ image: CGImage?, in rect: CGRect) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        pixels.frame = rect
        pixels.contents = image
        CATransaction.commit()
    }

    private func clearRegion() {
        guard live else { return }
        queued = nil
        requested = nil
        snapshot = nil
        display(nil, in: .zero)
    }

    func requestSelectionIfNeeded() {
        guard live, let rect = selection, !rect.isEmpty, rect != snapshot?.bounds, rect != requested else { return }
        clearRegion()
        requested = rect
        frameRequested?(rect)
    }

    func receive(_ frame: CaptureFrame) {
        guard live, requested == frame.bounds, selection == frame.bounds else { return }
        requested = nil
        snapshot = frame
        display(frame.image, in: frame.bounds)
        for i in marks.indices where marks[i].tool == .mosaic {
            marks[i].tile = frame.mosaic(marks[i].rect, block: 6 + marks[i].width * 2)
        }
        needsDisplay = true
        if let pending = queued {
            queued = nil
            finish(pending)
        }
    }

    /// During selection only transparent controls cover the live desktop.
    /// Once captured, keep just the selected pixels on a separate layer.
    func install(in panel: CapturePanel, imageRect: CGRect) {
        let size = panel.frame.size
        let root = NSView(frame: CGRect(origin: .zero, size: size))
        root.wantsLayer = true
        pixels.contentsGravity = .resize
        root.layer?.addSublayer(pixels)
        if let snapshot { display(snapshot.image, in: imageRect) }
        frame = root.bounds
        setBoundsOrigin(CGPoint(x: -imageRect.minX, y: -imageRect.minY))
        wantsLayer = true
        root.addSubview(self)
        panel.contentView = root
        panel.editor = self
        updateToolbar()
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
        if !toolbar.isHidden { addCursorRect(toolbar.frame, cursor: .arrow) }
    }

    private func makeToolbar() {
        toolbar.orientation = .horizontal
        toolbar.spacing = 2
        toolbar.alignment = .centerY
        toolbar.edgeInsets = NSEdgeInsets(top: 7, left: 7, bottom: 7, right: 7)
        toolbar.wantsLayer = true
        toolbar.layer?.cornerRadius = 14
        toolbar.layer?.cornerCurve = .continuous
        toolbar.layer?.backgroundColor = NSColor(srgbRed: 0.105, green: 0.12, blue: 0.14, alpha: 1).cgColor
        toolbar.layer?.borderWidth = 1
        toolbar.layer?.borderColor = NSColor.white.withAlphaComponent(0.15).cgColor
        toolbar.layer?.masksToBounds = false
        toolbar.layer?.shadowColor = NSColor.black.cgColor
        toolbar.layer?.shadowOpacity = 0.29
        toolbar.layer?.shadowOffset = CGSize(width: 0, height: -4)
        toolbar.layer?.shadowRadius = 9
        toolbar.appearance = NSAppearance(named: .darkAqua)
        addSubview(toolbar)
        let icons = [
            "cursorarrow", "rectangle", "oval", "line.diagonal", "arrow.up.right",
            "square.grid.3x3.fill", "rectangle.fill", "textformat",
        ]
        for (i, kind) in CaptureTool.allCases.enumerated() {
            let b = addButton(icons[i], "\(kind.rawValue)  \(kind.shortcut)", #selector(choose(_:)))
            b.tag = i
            toolButtons.append(b)
        }
        styleDivider = divider()
        colorButton = addButton("circle.fill", "切换颜色", #selector(color))
        widthButton = addButton("lineweight", "切换粗细与字号", #selector(weight))
        historyDivider = divider()
        undoButton = addButton("arrow.uturn.backward", "撤销  ⌘Z", #selector(undoMark))
        redoButton = addButton("arrow.uturn.forward", "重做  ⇧⌘Z", #selector(redoMark))
        clearButton = addButton("eraser", "清空标注  Q", #selector(clearMarks))
        divider()
        addButton("pin", "贴在桌面  T", #selector(pin))
        addButton("square.and.arrow.down", "保存  ⌘S · 按住 Shift 同时复制", #selector(save))
        addButton("xmark", "取消  Esc", #selector(cancel))
        addButton("return", "复制  ↩", #selector(copyResult), primary: true)
        toolbar.setFrameSize(toolbar.fittingSize)
    }

    @discardableResult
    private func divider() -> NSView {
        let box = NSView()
        box.wantsLayer = true
        box.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.17).cgColor
        box.widthAnchor.constraint(equalToConstant: 1).isActive = true
        box.heightAnchor.constraint(equalToConstant: 18).isActive = true
        if let previous = toolbar.arrangedSubviews.last { toolbar.setCustomSpacing(7, after: previous) }
        toolbar.addArrangedSubview(box)
        toolbar.setCustomSpacing(7, after: box)
        return box
    }

    @discardableResult
    private func addButton(_ symbol: String, _ label: String, _ action: Selector, primary: Bool = false)
        -> CaptureButton
    {
        let b = CaptureButton()
        b.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        b.title = ""
        b.target = self
        b.action = action
        b.primary = primary
        b.toolTip = label
        b.setAccessibilityLabel(label)
        b.isBordered = false
        b.refusesFirstResponder = true
        let side: CGFloat = canvas.width < 690 && live ? 24 : 32
        b.widthAnchor.constraint(equalToConstant: primary ? 68 : side).isActive = true
        b.heightAnchor.constraint(equalToConstant: 32).isActive = true
        toolbar.addArrangedSubview(b)
        return b
    }

    private func updateToolbar() {
        toolbar.isHidden = selection == nil || drag != nil
        defer {
            window?.invalidateCursorRects(for: self)
            needsDisplay = true
        }
        guard let r = selection, !toolbar.isHidden else { return }
        for (i, b) in toolButtons.enumerated() {
            b.selectedTool = CaptureTool.allCases[i] == tool
        }
        let showsStyle = tool != .select && tool != .redact
        let showsHistory = !marks.isEmpty || !redo.isEmpty || editing != nil
        for control in [styleDivider, colorButton, widthButton] {
            control.isHidden = !showsStyle
        }
        colorButton.isHidden = !showsStyle || tool == .mosaic
        for control in [historyDivider, undoButton, redoButton, clearButton] {
            control.isHidden = !showsHistory
        }
        toolbar.setFrameSize(toolbar.fittingSize)
        colorButton.swatch = colors[colorIndex]
        widthButton.weight = width
        undoButton.isEnabled = !marks.isEmpty || editing != nil
        redoButton.isEnabled = !redo.isEmpty
        clearButton.isEnabled = undoButton.isEnabled
        let size = toolbar.frame.size
        let x = min(bounds.maxX - size.width - 6, max(bounds.minX + 6, r.midX - size.width / 2))
        let y =
            r.minY >= bounds.minY + size.height + 18
            ? r.minY - size.height - 12
            : (r.maxY + size.height + 18 <= bounds.maxY ? r.maxY + 12 : bounds.minY + 16)
        toolbar.setFrameOrigin(CGPoint(x: max(bounds.minX, x), y: y))
    }

    private func use(_ kind: CaptureTool) {
        commitText()
        tool = kind
        window?.makeFirstResponder(self)
        updateToolbar()
    }
    @objc private func choose(_ b: NSButton) { use(CaptureTool.allCases[b.tag]) }
    @objc private func color() {
        colorIndex = (colorIndex + 1) % colors.count
        updateToolbar()
    }
    @objc private func weight() {
        width = width == 3 ? 6 : width == 6 ? 1 : 3
        widthButton.weight = width
    }
    @objc private func undoMark() {
        commitText()
        if let mark = marks.popLast() {
            redo.append(mark)
            updateToolbar()
        }
    }
    @objc private func redoMark() {
        if let mark = redo.popLast() {
            var restored = mark
            if restored.tool == .mosaic { restored.tile = snapshot?.mosaic(mark.rect, block: 6 + mark.width * 2) }
            marks.append(restored)
            updateToolbar()
        }
    }
    @objc private func clearMarks() {
        commitText()
        redo.append(contentsOf: marks.reversed())
        marks.removeAll()
        updateToolbar()
    }
    @objc func cancel() { cancelled?() }
    @objc private func pin() { finish(.pin) }
    @objc private func copyResult() { finish(.copy) }
    @objc private func save() {
        finish(
            NSEvent.modifierFlags.contains(.shift) || UserDefaults.standard.bool(forKey: "capture.saveCopies")
                ? .both : .save)
    }
    private func finish(_ action: CaptureOutput) {
        commitText()
        guard let selection, !selection.isEmpty else { return }
        if live, snapshot?.bounds != selection {
            requestSelectionIfNeeded()
            queued = action
            return
        }
        completed?(selection, marks, action)
    }

    private func commitText() {
        guard let field = editing else { return }
        editing = nil
        let value = field.stringValue
        let p = CGPoint(x: field.frame.minX + 2, y: field.frame.minY + 7)
        field.removeFromSuperview()
        if !value.isEmpty {
            marks.append(
                CaptureMark(
                    tool: .text, start: p, end: p, color: colors[colorIndex].cgColor, width: width, text: value))
            redo.removeAll()
        }
        window?.makeFirstResponder(self)
        updateToolbar()
    }

    func controlTextDidEndEditing(_ obj: Notification) { commitText() }

    private func text(at point: CGPoint, in rect: CGRect) {
        let h = 12 + width * 3 + 14
        let w = min(max(rect.width, 80), 380)
        let left = max(rect.minX, min(point.x, rect.maxX - min(50, w)))
        let frame = CGRect(
            x: left, y: max(rect.minY, min(rect.maxY - h, point.y - 7)),
            width: max(50, min(w, rect.maxX - left)), height: h)
        let field = NSTextField(frame: frame)
        field.font = .boldSystemFont(ofSize: 12 + width * 3)
        field.isBordered = false
        field.backgroundColor = .black.withAlphaComponent(0.48)
        field.textColor = colors[colorIndex]
        field.usesSingleLineMode = true
        field.delegate = self
        editing = field
        addSubview(field)
        window?.makeFirstResponder(field)
    }

    private func point(_ event: NSEvent) -> CGPoint {
        let p = convert(event.locationInWindow, from: nil)
        return CaptureGeometry.snapped(
            CGPoint(
                x: max(0, min(canvas.width, p.x)),
                y: max(0, min(canvas.height, p.y))), scale: scale)
    }

    private func corners(_ r: CGRect) -> [CGPoint] {
        [
            CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY),
            CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY),
            CGPoint(x: r.midX, y: r.minY), CGPoint(x: r.maxX, y: r.midY),
            CGPoint(x: r.midX, y: r.maxY), CGPoint(x: r.minX, y: r.midY),
        ]
    }

    override func mouseMoved(with event: NSEvent) {
        guard selection == nil, drag == nil else { return }
        let p = point(event)
        let next = windows.first { $0.0.contains(p) }?.0
        if next != hover {
            hover = next
            needsDisplay = true
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        if !UserDefaults.standard.bool(forKey: "capture.disableRightCancel") { cancel() }
    }
    override func mouseDown(with event: NSEvent) {
        commitText()
        window?.makeFirstResponder(self)
        origin = point(event)
        if let r = selection, tool != .select, r.contains(origin),
            !corners(r).contains(where: { hypot($0.x - origin.x, $0.y - origin.y) < 8 })
        {
            if tool == .text {
                text(at: origin, in: r)
                return
            }
            drag = .mark
            draft = CaptureMark(
                tool: tool, start: origin, end: origin, color: colors[colorIndex].cgColor, width: width)
        } else if let r = selection,
            let i = corners(r).firstIndex(where: { hypot($0.x - origin.x, $0.y - origin.y) < 8 })
        {
            dragRect = r
            drag = .resize(corners(r)[i / 4 * 4 + (i + 2) % 4], i)
        } else if let r = selection, r.contains(origin) {
            if event.clickCount == 2 {
                switch UserDefaults.standard.string(forKey: "capture.doubleClick") {
                case "pin": finish(.pin)
                case "save": save()
                case "none": break
                default: finish(.copy)
                }
                return
            }
            dragRect = r
            drag = .move
        } else {
            guard bounds == canvas || canvas.contains(convert(event.locationInWindow, from: nil)) else { return }
            drag = .new
            clearRegion()
            hover = nil
        }
        updateToolbar()
    }

    override func mouseDragged(with event: NSEvent) {
        let p = point(event)
        let old = draft?.rect
        switch drag {
        case .new: selection = CaptureGeometry.box(origin, p)
        case .resize(let anchor, let i):
            var rect = CaptureGeometry.box(anchor, p)
            if i == 4 || i == 6 {
                rect.origin.x = dragRect.minX
                rect.size.width = dragRect.width
            }
            if i == 5 || i == 7 {
                rect.origin.y = dragRect.minY
                rect.size.height = dragRect.height
            }
            selection = rect
        case .move:
            selection = CaptureGeometry.moved(dragRect, dx: p.x - origin.x, dy: p.y - origin.y, inside: canvas)
        case .mark:
            if let r = selection {
                draft?.end = CGPoint(x: max(r.minX, min(r.maxX, p.x)), y: max(r.minY, min(r.maxY, p.y)))
            }
        case nil: return
        }
        if live, let prior = snapshot?.bounds ?? requested, selection != prior {
            clearRegion()
        }
        if let draft, let old {
            setNeedsDisplay(old.union(draft.rect).insetBy(dx: -48, dy: -48))
        } else {
            needsDisplay = true
        }
    }

    override func mouseUp(with event: NSEvent) {
        guard let action = drag else { return }
        mouseDragged(with: event)
        drag = nil
        if case .mark = action, var mark = draft {
            if mark.tool == .mosaic { mark.tile = snapshot?.mosaic(mark.rect, block: 6 + width * 2) }
            if !mark.rect.isEmpty || mark.tool == .line || mark.tool == .arrow {
                marks.append(mark)
                redo.removeAll()
            }
            draft = nil
        } else if let r = selection, r.width < 2 || r.height < 2 {
            selection = windows.isEmpty && canvas != bounds ? canvas : nil
            if case .new = action, let win = windows.first(where: { $0.0.contains(origin) }) {
                choseWindow?(win.1)
                return
            }
        }
        requestSelectionIfNeeded()
        updateToolbar()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard editing == nil, event.modifierFlags.contains(.command) else {
            return super.performKeyEquivalent(with: event)
        }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "z": event.modifierFlags.contains(.shift) ? redoMark() : undoMark()
        case "s": save()
        case "c": finish(.copy)
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }

    override func keyDown(with event: NSEvent) {
        guard drag == nil else { return }
        if event.keyCode == 53 {
            cancel()
            return
        }
        if event.keyCode == 36 || event.keyCode == 76 {
            finish(.copy)
            return
        }
        if performKeyEquivalent(with: event) { return }
        let key = event.charactersIgnoringModifiers?.uppercased()
        if let kind = CaptureTool.allCases.first(where: { $0.shortcut == key }) {
            use(kind)
            return
        }
        switch key {
        case "D": if let previous { selection = previous.intersection(canvas) }
        case "F": selection = canvas
        case "T": finish(.pin)
        case "Q": clearMarks()
        default:
            guard let r = selection else { return }
            let step = (event.modifierFlags.contains(.shift) ? 10.0 : 1) / scale
            let dx = event.keyCode == 123 ? -step : event.keyCode == 124 ? step : 0
            let dy = event.keyCode == 125 ? -step : event.keyCode == 126 ? step : 0
            if event.modifierFlags.contains(.option) {
                selection = CGRect(x: r.minX, y: r.minY, width: max(1, r.width + dx), height: max(1, r.height + dy))
                    .intersection(canvas)
            } else {
                selection = CaptureGeometry.moved(r, dx: dx, dy: dy, inside: canvas)
            }
        }
        requestSelectionIfNeeded()
        updateToolbar()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        c.interpolationQuality = .none
        let region = selection ?? hover
        if selection != nil || !live {
            c.saveGState()
            c.addRect(bounds)
            if let region { c.addRect(region) }
            c.clip(using: .evenOdd)
            c.setFillColor(CGColor(srgbRed: 0.04, green: 0.07, blue: 0.10, alpha: live ? 0.29 : 0.54))
            c.fill(bounds)
            c.restoreGState()
        }
        if let r = region, !r.isEmpty {
            c.saveGState()
            c.clip(to: r)
            for mark in marks { mark.draw(c) }
            draft?.draw(c)
            for mark in marks where mark.tool == .redact { mark.draw(c) }
            c.restoreGState()
            let accent = NSColor(srgbRed: 0.03, green: 0.72, blue: 0.61, alpha: 1)
            c.setLineWidth(1)
            c.setStrokeColor(NSColor.white.withAlphaComponent(0.77).cgColor)
            c.stroke(r.insetBy(dx: -1.5, dy: -1.5))
            c.setStrokeColor(accent.cgColor)
            c.setLineWidth(1.5)
            c.stroke(r)
            if selection != nil {
                if drag == nil && r.width > 16 && r.height > 16 {
                    for p in corners(r) {
                        let handle = NSBezierPath(ovalIn: CGRect(x: p.x - 3.5, y: p.y - 3.5, width: 7, height: 7))
                        NSColor.white.setFill()
                        handle.fill()
                        accent.setStroke()
                        handle.lineWidth = 1.25
                        handle.stroke()
                    }
                }
                let w = Int((r.width * scale).rounded())
                let h = Int((r.height * scale).rounded())
                let above = r.maxY + 9
                let inside = r.maxY - 34
                let y =
                    above + 26 > bounds.maxY || (!toolbar.isHidden && toolbar.frame.minY > r.maxY) ? inside : above
                badge("\(w) × \(h) px", at: CGPoint(x: r.minX, y: y))
            }
        }
        if selection == nil, drag == nil {
            let label =
                previous == nil
                ? "拖动框选    ·    点按窗口    ·    F  全屏    ·    Esc  取消"
                : "拖动框选    ·    点按窗口    ·    F  全屏    ·    D  上次选区    ·    Esc  取消"
            badge(label, at: CGPoint(x: bounds.midX, y: bounds.minY + 44), centered: true)
        }
    }

    private func badge(_ label: String, at p: CGPoint, centered: Bool = false) {
        let s = NSAttributedString(
            string: label,
            attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
                .foregroundColor: NSColor.white,
            ])
        let width = ceil(s.size().width) + (centered ? 32 : 20)
        let height: CGFloat = centered ? 34 : 24
        let x = max(bounds.minX + 6, min(bounds.maxX - width - 6, centered ? p.x - width / 2 : p.x))
        let y = max(bounds.minY + 6, min(bounds.maxY - height - 6, p.y))
        let radius: CGFloat = centered ? 17 : 7
        let rect = CGRect(x: round(x), y: round(y), width: width, height: height)
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        NSColor(srgbRed: 0.085, green: 0.106, blue: 0.127, alpha: 1).setFill()
        path.fill()
        NSColor.white.withAlphaComponent(0.18).setStroke()
        path.stroke()
        s.draw(at: CGPoint(x: rect.midX - s.size().width / 2, y: rect.midY - s.size().height / 2))
    }
}
