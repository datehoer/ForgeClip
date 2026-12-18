import AppKit
import ForgeClipAppSupport
import ForgeClipCore
import Testing

@testable import ForgeClipApp

func sample(_ width: Int = 400, _ height: Int = 240) throws -> CaptureFrame {
    let ctx = try #require(CaptureFrame.bitmap(width, height))
    ctx.setFillColor(CGColor(gray: 1, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    ctx.setFillColor(CGColor(gray: 0, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height / 2))
    return CaptureFrame(image: try #require(ctx.makeImage()), size: CGSize(width: width / 2, height: height / 2))
}

private func red(_ image: CGImage) throws -> UInt8 {
    let ctx = try #require(CaptureFrame.bitmap(1, 1))
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    return try #require(ctx.data).load(as: UInt8.self)
}

struct CaptureTests {
    @Test func retinaCropAndEdges() throws {
        let f = try sample()
        let r = CGRect(x: 5.5, y: 68, width: 42, height: 24)
        #expect(
            CaptureGeometry.pixels(r, in: f.size, image: f.image) == CGRect(x: 11, y: 56, width: 84, height: 48))
        #expect(try red(#require(f.crop(r))) > 248)
        #expect(try red(#require(f.crop(r.offsetBy(dx: 0, dy: -60)))) < 5)
        #expect(CaptureGeometry.moved(r, dx: -500, dy: 500, inside: f.bounds).origin == CGPoint(x: 0, y: 96))
        #expect(
            CaptureGeometry.box(CGPoint(x: 20, y: 10), CGPoint(x: 1, y: 3))
                == CGRect(x: 1, y: 3, width: 19, height: 7))
        #expect(f.crop(.zero) == nil)
    }

    @Test func maskSurvivesMosaicAndPngRoundTrip() throws {
        let f = try sample()
        let r = CGRect(x: 20, y: 65, width: 60, height: 45)
        let mask = CaptureMark(tool: .redact, start: r.origin, end: CGPoint(x: r.maxX, y: r.maxY))
        var mosaic = mask
        mosaic.tool = .mosaic
        mosaic.tile = f.mosaic(r, block: 12)
        #expect(mosaic.tile?.width == 5)
        let out = try #require(f.render(r, marks: [mask, mosaic]))
        let bytes = try #require(CaptureCodec.encode(out))
        let src = try #require(CGImageSourceCreateWithData(bytes as CFData, nil))
        let png = try #require(CGImageSourceCreateImageAtIndex(src, 0, nil))
        #expect(png.width == 120 && png.height == 90)
        #expect(try red(png) < 28)
    }

    @Test func fileExportAndMissingFolder() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let image = try sample().image
        let png = try #require(CaptureCodec.encode(image))
        defaults.set(tmp.path, forKey: "capture.folder")
        for fmt in ["jpg", "tiff", "png"] {
            defaults.set(fmt, forKey: "capture.format")
            let url = try CaptureDestination(defaults: defaults).write(image: image, png: png)
            #expect(url.pathExtension == fmt)
            #expect(CaptureCodec.load(url)?.width == image.width)
            #expect(CaptureCodec.load(url, thumbnail: 100)?.width == 100)
        }
        defaults.set(tmp.appendingPathComponent("missing").path, forKey: "capture.folder")
        #expect(throws: (any Error).self) {
            try CaptureDestination(defaults: defaults).write(image: image, png: png)
        }
    }

    @Test func historyRoundTrip() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let path = tmp.appendingPathComponent("test.sqlite").path
        let writer = CaptureArchive(path: path)
        let png = try #require(CaptureCodec.encode(sample().image))
        for _ in 0..<2 {
            let ok = try await writer.record(
                png, width: 400, height: 240, sourceName: "Test", bundle: "local.test", limit: 10)
            #expect(ok)
        }
        let db = try SQLiteClipStore(path: path)
        let all = try db.allItems()
        #expect(all.count == 1 && all.first?.copyCount == 2)
        let meta = try ImageClipMetadata(jsonString: #require(all.first?.metadataJSON))
        let asset = ForgeClipDatabase.assetsDirectory(forDatabasePath: path).appendingPathComponent(
            meta.relativePath)
        #expect(try Data(contentsOf: asset) == png)
    }
}

@MainActor
@Suite(.serialized)
struct CaptureWindowTests {
    @Test func passivePanelsAndSelection() throws {
        _ = NSApplication.shared
        let before = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let pins = DesktopPins()
        let frame = try sample(1600, 1000)
        pins.add(frame.image, scale: 2)
        defer { pins.closeAll() }
        let pin = try #require(pins.panels.first)
        #expect(!pin.canBecomeKey && !pin.canBecomeMain)
        #expect(pin.styleMask.contains(.nonactivatingPanel))
        #expect(!pin.isKeyWindow)
        pins.toggle()
        #expect(!pin.isVisible)
        pins.toggle()
        #expect(pin.isVisible)
        #expect(NSWorkspace.shared.frontmostApplication?.processIdentifier == before)

        let p = CapturePanel(
            contentRect: frame.bounds, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
            defer: false)
        defer { p.orderOut(nil) }
        let last = CGRect(x: 10, y: 30, width: 80, height: 70)
        let editor = CaptureEditor(snapshot: frame, selected: nil, previous: last, windows: [])
        editor.install(in: p, imageRect: frame.bounds)
        func press(_ text: String, _ code: UInt16 = 0, _ flags: NSEvent.ModifierFlags = []) throws {
            let event = try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                    windowNumber: p.windowNumber, context: nil, characters: text, charactersIgnoringModifiers: text,
                    isARepeat: false, keyCode: code))
            editor.keyDown(with: event)
        }
        try press("d")
        #expect(editor.selection == last)
        try press("", 124)
        #expect(editor.selection?.minX == 10.5)
        try press("", 126, [.option, .shift])
        #expect(editor.selection?.height == 75)
        try press("f")
        #expect(editor.selection == frame.bounds)
        let toolbar = try #require(editor.subviews.compactMap { $0 as? NSStackView }.first)
        #expect(toolbar.frame.width > 400 && toolbar.frame.height > 25)
        var action: CaptureOutput?
        var cancelled = false
        editor.completed = { _, _, out in action = out }
        editor.cancelled = { cancelled = true }
        try press("", 53)
        #expect(cancelled && action == nil)
        try press("", 36)
        #expect(action == .copy)
        try press("t")
        #expect(action == .pin)
        // Exercise real view handlers on a generated frame. No events are posted to other apps.
        func mouse(_ type: NSEvent.EventType, _ pnt: CGPoint) throws {
            let ev = try #require(
                NSEvent.mouseEvent(
                    with: type, location: pnt, modifierFlags: [], timestamp: 0,
                    windowNumber: p.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 0))
            switch type {
            case .leftMouseDown: editor.mouseDown(with: ev)
            case .leftMouseDragged: editor.mouseDragged(with: ev)
            default: editor.mouseUp(with: ev)
            }
        }
        var rendered = [CaptureMark]()
        editor.completed = { _, marks, _ in rendered = marks }
        for key in ["1", "2", "3", "4", "5", "6"] {
            try press(key)
            try mouse(.leftMouseDown, CGPoint(x: 56, y: 140))
            try mouse(.leftMouseDragged, CGPoint(x: 190, y: 180))
            try mouse(.leftMouseUp, CGPoint(x: 190, y: 180))
        }
        try press("7")
        try mouse(.leftMouseDown, CGPoint(x: 210, y: 140))
        let input = try #require(editor.subviews.compactMap { $0 as? NSTextField }.first)
        input.stringValue = "标注"
        editor.controlTextDidEndEditing(Notification(name: NSControl.textDidEndEditingNotification, object: input))
        try press("", 36)
        #expect(rendered.map(\.tool) == [.rectangle, .ellipse, .line, .arrow, .redact, .mosaic, .text])
        try press("z", 6, .command)
        try press("", 36)
        #expect(rendered.count == 6)
        try press("Z", 6, [.command, .shift])
        try press("", 36)
        #expect(rendered.count == 7)
        try press("q")
        try press("", 36)
        #expect(rendered.isEmpty)
        if ProcessInfo.processInfo.environment["FORGECLIP_VERIFY_UI"] == "1" {
            p.orderFrontRegardless()
            p.makeKey()
            p.makeFirstResponder(editor)
            p.displayIfNeeded()
            #expect(NSWorkspace.shared.frontmostApplication?.processIdentifier == before)
            #expect(p.firstResponder === editor)
            #expect(editor.hitTest(CGPoint(x: 700, y: 150)) === editor)
            guard let root = p.contentView else { return }
            root.layoutSubtreeIfNeeded()
            let scale = 1
            let bitmap = try #require(CaptureFrame.bitmap(800 * scale, 500 * scale))
            root.layer?.render(in: bitmap)
            let cg = try #require(bitmap.makeImage())
            try #require(CaptureCodec.encode(cg)).write(to: URL(fileURLWithPath: ".local/fixture-editor.png"))
            p.orderOut(nil)
            #expect(NSWorkspace.shared.frontmostApplication?.processIdentifier == before)
        }
    }

    @Test func neverOverwriteANewerCopyAndSkipPrivateSources() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let path = tmp.appendingPathComponent("test.sqlite").path
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let services = try ForgeClipAppBootstrap.makeAppServices(
            databasePath: path, settingsPath: tmp.appendingPathComponent("prefs.json").path)
        let runner = services.pollingRunner
        runner.start(interval: 3600)
        defer { runner.stop() }
        let pipe = CaptureOutputPipeline(
            path: path, runner: runner, settings: services.settingsService, board: board)
        let frame = try sample()
        let revision = board.changeCount
        board.clearContents()
        board.setString("newer", forType: .string)
        #expect(!pipe.publish(Data([0]), expected: revision))
        #expect(board.string(forType: .string) == "newer")
        for id in ["com.apple.Passwords", "test.allowed"] {
            var successes = 0
            pipe.submit(
                frame, rect: frame.bounds, marks: [], action: .copy,
                source: SourceApplication(name: "fixture", bundleID: id), position: nil,
                onSuccess: { successes += 1 })
            for _ in 0..<200 where pipe.busy { try await Task.sleep(for: .milliseconds(10)) }
            #expect(!pipe.busy && successes == 1)
            #expect(board.data(forType: .png) != nil)
            let rows = try SQLiteClipStore(path: path).allItems()
            #expect(rows.count == (id == "test.allowed" ? 1 : 0))
        }
    }
}
