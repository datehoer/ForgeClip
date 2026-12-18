import AppKit
import ForgeClipAppSupport
import ForgeClipCore
import Testing

@testable import ForgeClipApp

// Opt-in. Use a synthetic desktop, a dedicated pasteboard and a disposable SQLite directory.
@Suite(.serialized)
@MainActor
struct CapturePerformanceTests {
    private static var enabled: Bool { ProcessInfo.processInfo.environment["FORGECLIP_BENCH"] == "1" }

    @Test func selectionDrag() throws {
        guard Self.enabled else { return }
        _ = NSApplication.shared
        let frame = try sample(3840, 2160)
        let panel = CapturePanel(
            contentRect: frame.bounds, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.hasShadow = false
        panel.backgroundColor = NSColor.black.withAlphaComponent(0.01)
        panel.isReleasedWhenClosed = false
        defer { panel.close() }
        let start = CACurrentMediaTime()
        let editor = CaptureEditor(snapshot: frame, selected: nil, previous: nil, windows: [])
        editor.install(in: panel, imageRect: frame.bounds)
        print("BENCH editor setup ms \(1000 * (CACurrentMediaTime() - start))")
        panel.setFrameOrigin(CGPoint(x: -20000, y: -20000))
        panel.orderFrontRegardless()
        func flush() {
            panel.displayIfNeeded()
            editor.displayIfNeeded()
            editor.layer?.displayIfNeeded()
            CATransaction.flush()
        }
        flush()

        func event(_ type: NSEvent.EventType, _ x: Int, _ y: Int) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(
                with: type, location: CGPoint(x: x, y: y), modifierFlags: [], timestamp: 0,
                windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 0))
        }
        editor.mouseDown(with: try event(.leftMouseDown, 100, 120))
        var times = [Double]()
        for i in 0...20 {
            let drag = try event(.leftMouseDragged, 600 + i * 50, 400 + i * 25)
            let t = CACurrentMediaTime()
            editor.mouseDragged(with: drag)
            flush()
            if i > 0 { times.append(1000 * (CACurrentMediaTime() - t)) }
        }
        let up = try event(.leftMouseUp, 1600, 900)
        let t = CACurrentMediaTime()
        editor.mouseUp(with: up)
        flush()
        print("BENCH mouse up ms \(1000 * (CACurrentMediaTime() - t))")
        print("BENCH drag @\(panel.backingScaleFactor)x ms median \(times.sorted()[9]) p95 \(times.sorted()[18])")
        #expect(editor.selection == CGRect(x: 100, y: 120, width: 1500, height: 780))
    }

    @Test func syntheticDesktop() async throws {
        guard Self.enabled else { return }
        _ = NSApplication.shared
        let c = try #require(CaptureFrame.bitmap(3840, 2160))
        for row in 0..<135 {
            for col in 0..<120 {
                c.setFillColor(
                    CGColor(
                        srgbRed: CGFloat((col * 117 + row * 31) % 256) / 255,
                        green: CGFloat((col * 17 + row * 73) % 256) / 255,
                        blue: CGFloat((col * 23 + row * 43) % 256) / 255, alpha: 1))
                c.fill(CGRect(x: col * 32, y: row * 16, width: 32, height: 16))
            }
        }
        let frame = CaptureFrame(image: try #require(c.makeImage()), size: CGSize(width: 1920, height: 1080))
        let region = CGRect(x: 100, y: 120, width: 600, height: 400)
        let marks = [
            CaptureMark(tool: .rectangle, start: CGPoint(x: 163, y: 140), end: CGPoint(x: 410, y: 245)),
            CaptureMark(tool: .arrow, start: CGPoint(x: 490, y: 360), end: CGPoint(x: 402, y: 251)),
            CaptureMark(tool: .text, start: CGPoint(x: 480, y: 372), end: .zero, text: "ForgeClip 截图测试"),
        ]
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let path = root.appendingPathComponent("bench.sqlite").path
        let writer = CaptureArchive(path: path)
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let services = try ForgeClipAppBootstrap.makeAppServices(
            databasePath: path, settingsPath: root.appendingPathComponent("settings.json").path)
        let pipeline = CaptureOutputPipeline(
            path: path, runner: services.pollingRunner, settings: services.settingsService, board: board)
        for (name, rect, content) in [("area", region, marks), ("4K", frame.bounds, [])] {
            var render = [Double]()
            var encode = [Double]()
            var write = [Double]()
            for i in 0..<16 {
                let start = CACurrentMediaTime()
                let image = try #require(frame.render(rect, marks: content))
                let t1 = CACurrentMediaTime()
                let bytes = try #require(CaptureCodec.encode(image))
                let t2 = CACurrentMediaTime()
                #expect(pipeline.publish(bytes, expected: board.changeCount))
                let t3 = CACurrentMediaTime()
                if i != 0 {
                    render.append(1000 * (t1 - start))
                    encode.append(1000 * (t2 - t1))
                    write.append(1000 * (t3 - t2))
                }
                if i == 0 { print("BENCH \(name) output bytes \(bytes.count)") }
            }
            print(
                "BENCH \(name) median ms render \(render.sorted()[7]) png \(encode.sorted()[7]) pasteboard \(write.sorted()[7])"
            )
        }
        var times = [Double]()
        for i in 0..<16 {
            let sub = try #require(frame.render(region.offsetBy(dx: CGFloat(i), dy: 0), marks: marks))
            let png = try #require(CaptureCodec.encode(sub))
            let start = CACurrentMediaTime()
            _ = try await writer.record(
                png, width: sub.width, height: sub.height, sourceName: "test", bundle: nil, limit: 1000)
            if i > 0 { times.append(1000 * (CACurrentMediaTime() - start)) }
        }
        print("BENCH archive new images median ms \(times.sorted()[7])")
        let pins = pipeline.pins
        let prior = NSWorkspace.shared.frontmostApplication?.processIdentifier
        defer { pins.closeAll() }
        let pinImage = try #require(frame.render(region, marks: marks, detach: true))
        pins.add(pinImage, scale: 2)
        let panel = try #require(pins.panels.first)
        let cpu = clock()
        try await Task.sleep(for: .seconds(3))
        print("BENCH synthetic pin process CPU % \(Double(clock()-cpu)/Double(CLOCKS_PER_SEC)/3*100)")
        #expect(!panel.isKeyWindow)
        #expect(NSWorkspace.shared.frontmostApplication?.processIdentifier == prior)
    }
}
