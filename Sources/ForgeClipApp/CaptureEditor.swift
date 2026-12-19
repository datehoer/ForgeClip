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
    let snapshot: CaptureFrame
    private let canvas: CGRect
    private let scale: CGFloat
    private let previous: CGRect?
    private let windows: [(CGRect, CGWindowID)]
    private let toolbar = NSStackView()
    private let recordingSelection: Bool
    private let startRecording: ((CGRect) -> Void)?
    private var recordButton: CaptureButton?
    private var toolButtons = [CaptureButton]()
    private var colorButton = CaptureButton()
    private var undoButton = CaptureButton()
    private var redoButton = CaptureButton()
    private let colors: [NSColor] = [
        NSColor(srgbRed: 251 / 255, green: 113 / 255, blue: 133 / 255, alpha: 1), .systemOrange, .systemYellow,
        .systemGreen, .systemBlue, .white, .black,
    ]
    private var colorIndex = 0
    private var width: CGFloat = 3
    private var tool: CaptureTool = .select
    private var editing: NSTextField?
    private var marks = [CaptureMark]()
    private var redo = [CaptureMark]()
    private var draft: CaptureMark?
    private(set) var hover: CGRect?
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
    var selectedWindowID: CGWindowID? {
        guard let selection, !selection.isEmpty,
              let front = windows.first(where: { !$0.0.intersection(selection).isEmpty }),
              front.0.contains(selection) else { return nil }
        return front.1
    }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    init(snapshot: CaptureFrame, selected: CGRect?, previous: CGRect?, windows: [(CGRect, CGWindowID)],
         recordingSelection: Bool = false, startRecording: ((CGRect) -> Void)? = nil) {
        self.recordingSelection = recordingSelection
        self.startRecording = startRecording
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

    required init?(coder: NSCoder) { fatalError() }

    // Keep one immutable background layer. The overlay never becomes part of the output.
    func install(in panel: CapturePanel, imageRect: CGRect) {
        let size = panel.frame.size
        let root = NSView(frame: CGRect(origin: .zero, size: size))
        root.wantsLayer = true
        let pixels = CALayer()
        pixels.frame = imageRect
        pixels.contents = snapshot.image
        pixels.contentsGravity = .resize
        root.layer?.addSublayer(pixels)
        frame = root.bounds
        setBoundsOrigin(CGPoint(x: -imageRect.minX, y: -imageRect.minY))
        wantsLayer = true
        root.addSubview(self)
        panel.contentView = root
        panel.editor = self
        updateHover(at: convert(panel.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil))
        updateToolbar()
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
        if !toolbar.isHidden { addCursorRect(toolbar.frame, cursor: .arrow) }
    }

    private func makeToolbar() {
        toolbar.orientation = .horizontal
        toolbar.spacing = 4
        toolbar.alignment = .centerY
        toolbar.edgeInsets = NSEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        toolbar.wantsLayer = true
        toolbar.layer?.cornerRadius = 14
        toolbar.layer?.cornerCurve = .continuous
        toolbar.layer?.backgroundColor =
            NSColor(srgbRed: 20 / 255, green: 23 / 255, blue: 31 / 255, alpha: 1).cgColor
        toolbar.layer?.borderWidth = 1
        toolbar.layer?.borderColor = NSColor.white.withAlphaComponent(0.15).cgColor
        toolbar.layer?.masksToBounds = false
        toolbar.layer?.shadowColor = NSColor.black.cgColor
        toolbar.layer?.shadowOpacity = 0.29
        toolbar.layer?.shadowOffset = CGSize(width: 0, height: -12)
        toolbar.layer?.shadowRadius = 16
        toolbar.appearance = NSAppearance(named: .darkAqua)
        addSubview(toolbar)
        let icons = ["cursor", "rect", "oval", "line", "arrow", "redact", "mosaic", "textTool"]
        for (i, kind) in CaptureTool.allCases.enumerated() {
            if kind == .redact { divider() }
            let b = addButton(icons[i], "\(kind.rawValue)  \(kind.shortcut)", #selector(choose(_:)))
            b.tag = i
            toolButtons.append(b)
        }
        divider()
        colorButton = addButton("swatch", "颜色、粗细与清空标注", #selector(styleMenu))
        undoButton = addButton("undo", "撤销  ⌘Z", #selector(undoMark))
        redoButton = addButton("redo", "重做  ⇧⌘Z", #selector(redoMark))
        divider()
        if startRecording != nil {
            recordButton = addButton("record", "录制选区  R", #selector(record))
        }
        addButton("pin", "贴在桌面  T", #selector(pin))
        addButton("save", "保存  ⌘S · 按住 Shift 同时复制", #selector(save))
        addButton("close", "取消  Esc", #selector(cancel))
        addButton("copyResult", "复制  ↩", #selector(copyResult), primary: true)
        toolbar.setFrameSize(toolbar.fittingSize)
    }

    @discardableResult
    private func divider() -> NSView {
        let box = NSView()
        box.wantsLayer = true
        box.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.17).cgColor
        box.widthAnchor.constraint(equalToConstant: 1).isActive = true
        box.heightAnchor.constraint(equalToConstant: 18).isActive = true
        toolbar.addArrangedSubview(box)
        return box
    }

    @discardableResult
    private func addButton(_ symbol: String, _ label: String, _ action: Selector, primary: Bool = false)
        -> CaptureButton
    {
        let b = CaptureButton()
        b.image = StudioArt.image(symbol)
        b.title = ""
        b.target = self
        b.action = action
        b.primary = primary
        b.toolTip = label
        b.setAccessibilityLabel(label)
        b.isBordered = false
        b.refusesFirstResponder = true
        // Three dividers, plus one gap between each pair of arranged views.
        let buttons: CGFloat = startRecording == nil ? 15 : 16
        let available = canvas.width - 12 - 20 - 3 - (buttons + 2) * toolbar.spacing
        let side: CGFloat = max(20, min(32, floor(available / buttons)))
        b.widthAnchor.constraint(equalToConstant: side).isActive = true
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
        colorButton.swatch = colorIndex == 0 ? nil : colors[colorIndex]
        undoButton.isEnabled = !marks.isEmpty || editing != nil
        redoButton.isEnabled = !redo.isEmpty
        recordButton?.isEnabled = marks.isEmpty && editing == nil
        recordButton?.toolTip = marks.isEmpty && editing == nil
            ? "录制选区  R · 选择声音并开始录制" : "录屏只录实时画面，请先清空标注"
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
    @objc private func styleMenu() {
        let menu = NSMenu()
        menu.autoenablesItems = false
        for (index, name) in ["玫红", "橙色", "黄色", "绿色", "蓝色", "白色", "黑色"].enumerated() {
            let item = menu.addItem(withTitle: name, action: #selector(setColor(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.state = colorIndex == index ? .on : .off
        }
        menu.addItem(.separator())
        for (size, title) in [(1, "细 · 小字"), (3, "中 · 常规"), (6, "粗 · 大字")] {
            let item = menu.addItem(withTitle: title, action: #selector(setWeight(_:)), keyEquivalent: "")
            item.target = self
            item.tag = size
            item.state = width == CGFloat(size) ? .on : .off
        }
        menu.addItem(.separator())
        let clear = menu.addItem(withTitle: "清空标注  Q", action: #selector(clearMarks), keyEquivalent: "")
        clear.target = self
        clear.isEnabled = undoButton.isEnabled
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: -4), in: colorButton)
    }
    @objc private func setColor(_ item: NSMenuItem) {
        commitText()
        colorIndex = item.tag
        updateToolbar()
    }
    @objc private func setWeight(_ item: NSMenuItem) {
        commitText()
        width = CGFloat(item.tag)
        updateToolbar()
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
            if restored.tool == .mosaic { restored.tile = snapshot.mosaic(mark.rect, block: 6 + mark.width * 2) }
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
    @objc private func record() {
        // A screenshot privacy mask cannot protect the live stream.
        guard marks.isEmpty, editing == nil, let selection, !selection.isEmpty else { return }
        startRecording?(selection)
    }
    @objc private func copyResult() { finish(.copy) }
    @objc private func save() {
        finish(
            NSEvent.modifierFlags.contains(.shift) || UserDefaults.standard.bool(forKey: "capture.saveCopies")
                ? .both : .save)
    }
    private func finish(_ action: CaptureOutput) {
        commitText()
        guard let selection, !selection.isEmpty else { return }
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
        updateToolbar()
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
        updateHover(at: convert(event.locationInWindow, from: nil))
    }

    func updateHover(at point: CGPoint) {
        guard selection == nil, drag == nil else { return }
        let next = windows.first { $0.0.contains(point) }?.0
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
            if mark.tool == .mosaic { mark.tile = snapshot.mosaic(mark.rect, block: 6 + width * 2) }
            if !mark.rect.isEmpty || mark.tool == .line || mark.tool == .arrow {
                marks.append(mark)
                redo.removeAll()
            }
            draft = nil
        } else if let r = selection, r.width < 2 || r.height < 2 {
            selection = windows.isEmpty && canvas != bounds ? canvas : nil
            if case .new = action, let win = windows.first(where: { $0.0.contains(origin) }) {
                // Clicking crops the highlighted portion of this same desktop frame.
                selection = win.0.intersection(canvas)
            }
        }
        if recordingSelection, case .new = action, selection != nil {
            record()
        }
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
            if recordingSelection { record(); return }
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
        case "D":
            if let previous {
                selection = previous.intersection(canvas)
                if recordingSelection { record(); return }
            }
        case "F":
            selection = canvas
            if recordingSelection { record(); return }
        case "R": record()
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
        updateToolbar()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        c.interpolationQuality = .none
        let region = selection ?? hover
        c.saveGState()
        c.addRect(bounds)
        if let region { c.addRect(region) }
        // This is the first paint on a clear overlay layer. The frozen image
        // lives underneath it, so blending the tint with transparent pixels is redundant.
        c.setBlendMode(.copy)
        c.setFillColor(
            CGColor(
                srgbRed: 0.04, green: 0.07, blue: 0.10, alpha: region == nil ? 0.18 : 0.50))
        c.drawPath(using: .eoFill)
        c.restoreGState()
        if let r = region, !r.isEmpty {
            c.saveGState()
            c.clip(to: r)
            for mark in marks { mark.draw(c) }
            draft?.draw(c)
            for mark in marks where mark.tool == .redact { mark.draw(c) }
            c.restoreGState()
            drawOutline(r, in: c, targetingWindow: selection == nil)
            if selection != nil {
                if drag == nil && r.width > 16 && r.height > 16 {
                    for p in corners(r) {
                        StudioArt.image("handle")?.draw(
                            at: CGPoint(x: p.x - 4.5, y: p.y - 4.5), from: .zero, operation: .sourceOver,
                            fraction: 1)
                    }
                }
                let w = Int((r.width * scale).rounded())
                let h = Int((r.height * scale).rounded())
                let above = r.maxY + 9
                let inside = r.maxY - 34
                let y =
                    above + 26 > bounds.maxY || (!toolbar.isHidden && toolbar.frame.minY > r.maxY) ? inside : above
                badge("\(w) × \(h) px   @\(scale.formatted())x", at: CGPoint(x: r.minX, y: y))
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

    private func drawOutline(_ rect: CGRect, in context: CGContext, targetingWindow: Bool) {
        // Draw inside the window so all four edges stay visible even when it fills the display.
        let thickness = min(targetingWindow ? 3.0 : 2.0, min(rect.width, rect.height) / 2)
        guard thickness > 0 else { return }
        let edge = rect.insetBy(dx: thickness / 2, dy: thickness / 2)
        context.saveGState()
        defer { context.restoreGState() }
        context.setStrokeColor(CGColor(gray: 0.025, alpha: 0.85))
        context.stroke(edge, width: thickness + 2)
        context.setStrokeColor(CGColor(srgbRed: 0, green: 0.85, blue: 1, alpha: 1))
        context.stroke(edge, width: thickness)
        guard targetingWindow, min(rect.width, rect.height) >= 36 else { return }
        let length = min(19, min(edge.width, edge.height) / 4)
        context.setStrokeColor(CGColor(gray: 1, alpha: 1))
        context.setLineWidth(thickness)
        for corner in corners(edge).prefix(4) {
            let dx = corner.x == edge.minX ? length : -length
            let dy = corner.y == edge.minY ? length : -length
            context.move(to: CGPoint(x: corner.x + dx, y: corner.y))
            context.addLine(to: corner)
            context.addLine(to: CGPoint(x: corner.x, y: corner.y + dy))
        }
        context.strokePath()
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
