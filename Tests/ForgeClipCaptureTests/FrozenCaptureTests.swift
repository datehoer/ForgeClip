import AppKit
import Testing

@testable import ForgeClipApp

@MainActor
struct FrozenCaptureTests {
    @Test func exactRetinaRegion() throws {
        let rect = CGRect(x: 139.5, y: 91, width: 320.5, height: 170)
        let config = CaptureCoordinator.displayConfiguration(size: CGSize(width: 1512, height: 982), scale: 2)
        #expect(config.width == 3024 && config.height == 1964 && !config.showsCursor)
        let image = try sample(641, 340).image
        let frame = CaptureFrame(image: image, size: rect.size, origin: rect.origin)
        #expect(frame.crop(rect) === image)
        let sub = try #require(frame.crop(CGRect(x: 150, y: 110, width: 10, height: 15)))
        #expect(sub.width == 20 && sub.height == 30)
        let mark = CaptureMark(tool: .redact, start: CGPoint(x: 150, y: 201), end: CGPoint(x: 175, y: 214))
        let marked = try #require(frame.render(rect, marks: [mark]))
        let c = try #require(CaptureFrame.bitmap(1, 1))
        c.draw(marked, in: CGRect(x: -31, y: -235, width: marked.width, height: marked.height))
        #expect(try #require(c.data).load(as: UInt8.self) < 40)
    }

    @Test func oneFrameForSelectionResizeMarksWindowAndFullScreen() throws {
        _ = NSApplication.shared
        let rect = CGRect(x: 0, y: 0, width: 993.5, height: 458)
        let p = CapturePanel(
            contentRect: rect, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        defer { p.orderOut(nil) }
        p.isOpaque = false
        p.backgroundColor = NSColor.black.withAlphaComponent(0.01)
        let pixels = try sample(1987, 916).image
        let frame = CaptureFrame(image: pixels, size: rect.size)
        let front = CGRect(x: 44, y: 296, width: 224, height: 129)
        let editor = CaptureEditor(
            snapshot: frame, selected: nil, previous: nil, windows: [(front, 7), (rect, 42)])
        editor.install(in: p, imageRect: rect)
        var outputs = [CGRect]()
        editor.completed = { r, _, action in
            #expect(action == .copy)
            outputs.append(r)
        }
        func mouse(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat) throws {
            let e = try #require(
                NSEvent.mouseEvent(
                    with: type, location: CGPoint(x: x, y: y), modifierFlags: [],
                    timestamp: 0, windowNumber: p.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                    pressure: 0))
            switch type {
            case .leftMouseDown: editor.mouseDown(with: e)
            case .leftMouseDragged: editor.mouseDragged(with: e)
            default: editor.mouseUp(with: e)
            }
        }
        editor.updateHover(at: CGPoint(x: 88, y: 384))
        #expect(editor.hover == front)
        editor.updateHover(at: CGPoint(x: 510, y: 135))
        #expect(editor.hover == rect)
        editor.updateHover(at: CGPoint(x: -1, y: 5))
        #expect(editor.hover == nil)
        try mouse(.leftMouseDown, 132, 95)
        try mouse(.leftMouseDragged, 630, 345)
        #expect(editor.snapshot.image === pixels && outputs.isEmpty)
        try mouse(.leftMouseUp, 905, 260)
        let first = CGRect(x: 132, y: 95, width: 773, height: 165)
        #expect(editor.selection == first)
        // Resizing should keep every original pixel available.
        try mouse(.leftMouseDown, 518.5, 260)
        try mouse(.leftMouseDragged, 550, 308)
        #expect(editor.snapshot.image === pixels)
        try mouse(.leftMouseUp, 550, 308)
        let second = CGRect(x: 132, y: 95, width: 773, height: 213)
        #expect(editor.selection == second)
        let enter = try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: p.windowNumber, context: nil, characters: "\r", charactersIgnoringModifiers: "\r",
                isARepeat: false, keyCode: 36))
        editor.keyDown(with: enter)
        #expect(outputs == [second])
        let crop = try #require(editor.snapshot.render(second, marks: []))
        #expect(crop.width == 1546 && crop.height == 426)
        let bar = try #require(editor.subviews.compactMap { $0 as? NSStackView }.first)
        #expect(!bar.isHidden && !bar.frame.intersects(second) && rect.contains(bar.frame))
        let compactWidth = bar.frame.width
        let tools = bar.arrangedSubviews.compactMap { $0 as? CaptureButton }
        #expect(compactWidth == 571 && bar.frame.height == 48)
        let arrow = try #require(tools.first { $0.toolTip?.contains("箭头") == true })
        arrow.performClick(nil)
        #expect(bar.frame.width == compactWidth && arrow.selectedTool)
        try mouse(.leftMouseDown, 230, 220)
        try mouse(.leftMouseUp, 450, 200)
        #expect(editor.snapshot.image === pixels)
        #expect(bar.frame.width == compactWidth && tools.count == 15)
        let copy = try #require(tools.first { $0.primary })
        #expect(copy === tools.last && copy.title.isEmpty && copy.image?.isValid == true)
        #expect(copy.toolTip == "复制  ↩" && copy.accessibilityLabel() == copy.toolTip)
        copy.performClick(nil)
        #expect(outputs == [second, second])
        try mouse(.leftMouseDown, 88, 384)
        try mouse(.leftMouseUp, 88, 384)
        #expect(editor.selectedWindowID == 7 && editor.selection == front)
        let full = try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [],
                timestamp: 0, windowNumber: p.windowNumber, context: nil, characters: "f",
                charactersIgnoringModifiers: "f", isARepeat: false, keyCode: 3))
        editor.keyDown(with: full)
        #expect(editor.selection == rect && editor.selectedWindowID == nil)
        #expect(editor.snapshot.crop(rect) === pixels)
        editor.keyDown(with: enter)
        #expect(outputs == [second, second, rect])
    }

    @Test func allFourEdgesVisibleOnMaximizedWindow() throws {
        _ = NSApplication.shared
        let frame = try sample(1600, 1000)
        let editor = CaptureEditor(snapshot: frame, selected: nil, previous: nil, windows: [(frame.bounds, 42)])
        editor.updateHover(at: CGPoint(x: 60, y: 120))
        let context = try #require(CaptureFrame.bitmap(1600, 1000))
        context.scaleBy(x: 2, y: 2)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        editor.draw(frame.bounds)
        NSGraphicsContext.restoreGraphicsState()
        let data = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        for (x, y) in [(1, 500), (1598, 500), (800, 1), (800, 998)] {
            let offset = y * context.bytesPerRow + x * 4
            #expect(data[offset] < 25 && data[offset + 1] > 200 && data[offset + 2] > 245)
        }
    }

    @Test func visibleWindowEdgesAndCleanOutput() throws {
        _ = NSApplication.shared
        let canvas = CGRect(x: 0, y: 0, width: 1040, height: 740)
        let windowRect = CGRect(x: 80, y: 110, width: 880, height: 560)
        for theme in ["light", "dark"] {
            let base = try #require(CaptureFrame.bitmap(1040, 740))
            base.setFillColor(CGColor(srgbRed: 0.23, green: 0.25, blue: 0.40, alpha: 1))
            base.fill(canvas)
            base.setFillColor(CGColor(gray: theme == "light" ? 1 : 0, alpha: 1))
            base.fill(windowRect)
            let preview = ProcessInfo.processInfo.environment["FORGECLIP_PREVIEW_FIXTURES"]
            if let preview {
                // Only use generated fixture images, never the user's screen or clipboard.
                let url = URL(fileURLWithPath: preview).appending(path: "studio-history-\(theme).png")
                let fixture = try #require(CaptureCodec.load(url))
                base.draw(fixture, in: windowRect)
            }
            let frame = CaptureFrame(image: try #require(base.makeImage()), size: canvas.size)
            let panel = CapturePanel(
                contentRect: canvas, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
            )
            panel.isReleasedWhenClosed = false
            defer {
                panel.orderOut(nil)
                panel.close()
            }
            let editor = CaptureEditor(snapshot: frame, selected: nil, previous: nil, windows: [(windowRect, 1)])
            editor.install(in: panel, imageRect: canvas)
            editor.updateHover(at: CGPoint(x: 100, y: 600))
            #expect(editor.hover == windowRect && editor.selection == nil)
            let output = try #require(CaptureFrame.bitmap(1040, 740))
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: output, flipped: false)
            editor.draw(canvas)
            NSGraphicsContext.restoreGraphicsState()
            let bytes = try #require(output.data).assumingMemoryBound(to: UInt8.self)
            // Like the editor's own layer, the overlay is clear inside the target
            // and half-opaque outside. The underlying pixels stay on a separate layer.
            let row = output.bytesPerRow * 370
            #expect(bytes[row + 520 * 4 + 3] == 0)
            #expect((127...128).contains(bytes[row + 40 * 4 + 3]))
            for x in [81, 958] {
                let offset = output.bytesPerRow * 370 + x * 4
                #expect(bytes[offset] < 25 && bytes[offset + 1] > 200 && bytes[offset + 2] > 245)
            }
            let cropped = try #require(frame.render(windowRect, marks: []))
            #expect(cropped.width == 880 && cropped.height == 560)
            if preview != nil {
                base.draw(try #require(output.makeImage()), in: canvas)
                let image = try #require(base.makeImage())
                try #require(CaptureCodec.encode(image)).write(
                    to: URL(fileURLWithPath: ".local/frozen-\(theme).png"))
            } else {
                let sample = try #require(CaptureFrame.bitmap(1, 1))
                sample.draw(cropped, in: CGRect(x: -1, y: -260, width: 880, height: 560))
                let pixel = try #require(sample.data).assumingMemoryBound(to: UInt8.self)
                #expect(pixel[0] == pixel[1] && pixel[1] == pixel[2])
                #expect(pixel[0] == (theme == "light" ? 255 : 0))
            }
        }
    }
}
