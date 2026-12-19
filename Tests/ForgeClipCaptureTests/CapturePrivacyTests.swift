import AppKit
import ForgeClipAppSupport
import ForgeClipCore
import Testing
@testable import ForgeClipApp

@MainActor
struct CapturePrivacyTests {
    private let a = CGRect(x: 50, y: 80, width: 200, height: 150)
    private let b = CGRect(x: 450, y: 80, width: 200, height: 150)
    private let allowed = SourceApplication(name: "Editor", bundleID: "test.editor")
    private let blocked = SourceApplication(name: "Passwords", bundleID: "com.apple.Passwords")

    @Test func movingResizingNudgingAndRestoringRecomputeWindow() throws {
        _ = NSApplication.shared
        let frame = try sample(1600, 1000)
        let panel = CapturePanel(contentRect: frame.bounds, styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
        defer { panel.orderOut(nil) }
        let editor = CaptureEditor(snapshot: frame, selected: nil, previous: a, windows: [(a, 7), (b, 8)])
        editor.install(in: panel, imageRect: frame.bounds)
        func mouse(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat = 150) throws {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: CGPoint(x: x, y: y), modifierFlags: [], timestamp: 0,
                windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 0))
            switch type {
            case .leftMouseDown: editor.mouseDown(with: event)
            case .leftMouseDragged: editor.mouseDragged(with: event)
            default: editor.mouseUp(with: event)
            }
        }
        func key(_ text: String, _ code: UInt16 = 0) throws {
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber,
                context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code))
            editor.keyDown(with: event)
        }
        try mouse(.leftMouseDown, 150)
        try mouse(.leftMouseUp, 150)
        #expect(editor.selectedWindowID == 7)
        try mouse(.leftMouseDown, 150)
        try mouse(.leftMouseDragged, 550)
        try mouse(.leftMouseUp, 550)
        #expect(editor.selection == b)
        #expect(editor.selectedWindowID == 8)
        try key("", 124)
        #expect(editor.selectedWindowID == nil)
        try key("d")
        #expect(editor.selectedWindowID == 7)
        try mouse(.leftMouseDown, a.maxX, a.midY)
        try mouse(.leftMouseUp, b.midX, a.midY)
        #expect(editor.selectedWindowID == nil)
        try key("f")
        #expect(editor.selection == frame.bounds)
        #expect(editor.selectedWindowID == nil)
    }

    @Test func mixedOrUnknownRegionsCannotEnterHistoryButCopyStillWorks() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let path = root.appendingPathComponent("capture.sqlite").path
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let services = try ForgeClipAppBootstrap.makeAppServices(
            databasePath: path, settingsPath: root.appendingPathComponent("settings").path,
            pasteboardReader: SystemPasteboardReader(pasteboard: board))
        let runner = services.pollingRunner
        runner.start(interval: 3600)
        defer { runner.stop() }
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let output = CaptureOutputPipeline(path: path, runner: runner, settings: services.settingsService,
                                           board: board, defaults: defaults)
        let frame = try sample(1600, 1000)
        let unknown = CGRect(x: 10, y: 300, width: 50, height: 50)
        let map = CapturePrivacy(windows: [
            .init(bounds: a, id: 7, owner: allowed), .init(bounds: b, id: 8, owner: blocked),
            .init(bounds: unknown, id: 9, owner: nil),
        ])
        #expect(map.owner(of: 8) == blocked)
        #expect(map.sources(in: a) == [allowed])
        #expect(map.sources(in: a.union(b)) == [allowed, blocked])
        #expect(map.sources(in: unknown) == nil)
        #expect(map.sources(in: frame.bounds) == nil)
        let db = try SQLiteClipStore(path: path)
        defaults.set(false, forKey: CaptureOutputPipeline.historyKey)
        output.submit(frame, rect: a, marks: [], action: .copy, source: allowed, position: nil)
        for _ in 0..<200 where output.busy { try await Task.sleep(for: .milliseconds(10)) }
        #expect(board.data(forType: .png) != nil && !output.busy)
        #expect(runner.poll().lastResult == .unchanged)
        #expect(try db.itemCount() == 0)
        defaults.removeObject(forKey: CaptureOutputPipeline.historyKey)
        for rect in [b, a.union(b), unknown, frame.bounds, a] {
            let sources = map.sources(in: rect)
            let previous = board.changeCount
            output.submit(frame, rect: rect, marks: [], action: .copy, source: allowed, position: nil,
                          archive: sources != nil, visibleSources: sources ?? [])
            for _ in 0..<200 where output.busy { try await Task.sleep(for: .milliseconds(10)) }
            #expect(!output.busy)
            #expect(board.changeCount != previous)
            #expect(board.data(forType: .png) != nil)
            #expect(runner.poll().lastResult == .unchanged)
            #expect(try db.itemCount() == (rect == a ? 1 : 0))
        }
    }
}
