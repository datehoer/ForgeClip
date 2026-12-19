import AppKit
import ForgeClipCore
import SwiftUI
import Testing

@testable import ForgeClipApp

@MainActor
struct StudioTests {
    private func populate(_ store: SQLiteClipStore) throws {
        let swift = """
            // Keep the latest local copy
            public func save(_ clip: Clip) throws {
              try database.write { db in
                if var record = try ClipRecord
                  .filter(Column("hash") == clip.hash)
                  .fetchOne(db) {
                  record.copyCount += 1
                  record.lastCopiedAt = Date()
                  try record.update(db)
                  return
                }
                try ClipRecord(clip).insert(db)
              }
            }
            """
        let rows: [(ClipContentType, String, String)] = [
            (.code, "Cursor", swift),
            (.shell, "Terminal", "DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer"),
            (.text, "备忘录", "整理今天的会议笔记和后续计划"),
            (.json, "Warp", #"{"model":"local","stream":true,"limit":20}"#),
            (.prompt, "Notes", "请检查这段 Swift 代码的线程安全性。"),
            (.url, "Safari", "https://github.com/datehoer/ForgeClip"),
            (.code, "Xcode", "let path = assets.appendingPathComponent(name)"),
        ]
        for (i, row) in rows.enumerated() {
            let time = Date().addingTimeInterval(-Double(120 + 600 * i))
            try store.save(
                ClipItem(
                    id: String(i), content: row.2, contentHash: "sample-\(i)", contentType: row.0,
                    sourceAppName: row.1,
                    createdAt: time, updatedAt: time, lastCopiedAt: time, copyCount: i < 2 ? 4 : 1, pasteCount: 2,
                    isPinned: i < 2))
        }
    }

    @Test func countsAcrossPages() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try SQLiteClipStore(path: folder.appending(path: "test.sqlite").path)
        try populate(store)
        let all = try store.counts(query: "")
        #expect(all.total == 7 && all.pinned == 2)
        #expect(all.byType[.code] == 2)
        let result = try store.counts(query: "Cursor")
        #expect(result.total == 1 && result.pinned == 1)
        #expect(try store.counts(query: "%").total == 0)
        #expect(try store.recentItems(limit: 2, offset: 0).count < all.total)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["FORGECLIP_VERIFY_STUDIO"] == "1"))
    func renderStudio() async throws {
        _ = NSApplication.shared
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let path = folder.appending(path: "sample.sqlite").path
        try populate(SQLiteClipStore(path: path))
        let model = ForgeClipAppModel(
            environment: ["FORGECLIP_DATABASE_PATH": path], startBackgroundServices: false, pasteboardReader: EmptyStudioPasteboard())
        let history = try #require(model.historyMenuModel)
        let settings = try #require(model.settingsEditorModel)
        let runner = try #require(model.runner)
        let panel = try #require(model.historyPanelModel)
        runner.start(interval: 3600)
        defer { runner.stop() }
        panel.show()
        for style in [NSAppearance.Name.darkAqua, .aqua] {
            let keys = HistoryKeys()
            let root = HistoryPanelRootView(
                keys: keys, history: history, panelModel: panel, runner: runner, databasePath: path,
                openSettingsAction: {}, captureAction: {}, pinImageAction: { _ in }, closeAction: {},
                beforePasteAction: {})
            try await render(root, size: CGSize(width: 880, height: 560), style: style, name: "history") {
                let down = try #require(
                    NSEvent.keyEvent(
                        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                        context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false,
                        keyCode: 125))
                #expect(keys.handle?(down) == true)
                #expect(history.selectedItemID == "1")
                history.select(id: "0")
            }
        }
        let keys = HistoryKeys()
        let filtered = HistoryPanelRootView(
            keys: keys, history: history, panelModel: panel, runner: runner, databasePath: path,
            openSettingsAction: {}, captureAction: {}, pinImageAction: { _ in }, closeAction: {},
            beforePasteAction: {}, filter: .code)
        try await render(filtered, size: CGSize(width: 880, height: 560), style: .darkAqua, name: "filtered") {
            let down = try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
                    characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: 125))
            #expect(keys.handle?(down) == true)
            #expect(history.selectedItemID == "1")
            #expect(keys.handle?(down) == true)
            #expect(history.selectedItemID == "3")
        }
        keys.handle = nil
        let domain = UUID().uuidString
        let prefs = try #require(UserDefaults(suiteName: domain))
        defer { prefs.removePersistentDomain(forName: domain) }
        prefs.set("standard", forKey: MenuBarMode.defaultsKey)
        for tab in SettingsTab.allCases {
            for style in [NSAppearance.Name.darkAqua, .aqua] {
                let view = SettingsView(
                    model: settings, databasePath: "~/Library/Application Support/ForgeClip/forgeclip.sqlite",
                    runner: runner, selectedTab: tab).defaultAppStorage(prefs)
                try await render(view, size: CGSize(width: 740, height: 620), style: style, name: tab.art) {}
            }
        }
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["FORGECLIP_VERIFY_STUDIO"] == "1"))
    func renderCaptureToolbar() async throws {
        _ = NSApplication.shared
        let rect = CGRect(x: 0, y: 0, width: 860, height: 420)
        let window = CapturePanel(
            contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let editor = CaptureEditor(
            snapshot: try sample(1720, 840), selected: CGRect(x: 90, y: 110, width: 680, height: 226),
            previous: nil,
            windows: [], startRecording: { _ in })
        editor.install(in: window, imageRect: rect)
        let bar = try #require(editor.subviews.compactMap { $0 as? NSStackView }.first)
        let buttons = bar.arrangedSubviews.compactMap { $0 as? CaptureButton }
        #expect(buttons.count == 16 && bar.frame.size == CGSize(width: 607, height: 48))
        #expect(buttons.allSatisfy { $0.image?.isValid == true })
        buttons[1].performClick(nil)
        window.setFrameOrigin(NSPoint(x: -20000, y: -20000))
        window.orderFrontRegardless()
        try await Task.sleep(for: .milliseconds(100))
        window.contentView?.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        window.contentView?.display()
        bar.display()
        let ctx = try #require(CaptureFrame.bitmap(Int(bar.frame.width + 52) * 2, 200))
        ctx.scaleBy(x: 2, y: 2)
        ctx.translateBy(x: 26, y: 38)
        bar.layer?.render(in: ctx)
        let image = try #require(ctx.makeImage())
        try #require(CaptureCodec.encode(image)).write(to: URL(fileURLWithPath: ".local/studio-toolbar.png"))
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["FORGECLIP_VERIFY_STUDIO"] == "1"))
    func renderRecordingControls() throws {
        _ = NSApplication.shared
        let session = ScreenRecording(notice: CaptureNotice())
        session.audio = RecordingAudio(system: true)
        let controls = RecordingControls(session: session)
        for phase in [ScreenRecording.Phase.options, .permissionDenied, .recording(Date().addingTimeInterval(-12)), .paused(12), .chooseFormat] {
            let renderer = ImageRenderer(content: controls.controls(for: phase))
            renderer.scale = 2
            let image = try #require(renderer.cgImage)
            #expect(image.width == 624 && image.height == 96)
            let name = switch phase {
            case .options: "audio"
            case .permissionDenied: "denied"
            case .chooseFormat: "formats"
            case .paused: "paused"
            default: "timer"
            }
            try #require(CaptureCodec.encode(image)).write(to: URL(fileURLWithPath: ".local/record-\(name).png"))
        }
    }

    private func render<Content: View>(
        _ content: Content, size: CGSize, style: NSAppearance.Name, name: String, check: () throws -> Void
    ) async throws {
        let window = NSPanel(
            contentRect: CGRect(origin: .zero, size: size),
            styleMask: [
                .titled, .closable, .resizable, .miniaturizable, .nonactivatingPanel, .fullSizeContentView,
            ], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer {
            window.orderOut(nil)
            window.close()
        }
        window.appearance = NSAppearance(named: style)
        let host = NSHostingController(rootView: content)
        host.sizingOptions = []
        window.contentViewController = host
        installStudioChrome(window, size: size)
        let view = host.view
        window.setFrameOrigin(NSPoint(x: -20000, y: -20000))
        window.orderFrontRegardless()
        try await Task.sleep(for: .milliseconds(180))
        view.layoutSubtreeIfNeeded()
        #expect(view.bounds.size == size)
        window.displayIfNeeded()
        view.display()
        let bitmap = try #require(CaptureFrame.bitmap(Int(size.width) * 2, Int(size.height) * 2))
        bitmap.scaleBy(x: 2, y: 2)
        bitmap.translateBy(x: 0, y: size.height)
        bitmap.scaleBy(x: 1, y: -1)
        view.layer?.render(in: bitmap)
        let point = (name == "history" || name == "filtered") ? CGPoint(x: 21, y: 28) : CGPoint(x: 21, y: 18)
        let hit = view.superview?.hitTest(view.convert(point, to: nil))
        #expect(hit is NSButton)
        let theme = style == .aqua ? "light" : "dark"
        let cg = try #require(bitmap.makeImage())
        let data = try #require(CaptureCodec.encode(cg))
        try data.write(to: URL(fileURLWithPath: ".local/studio-\(name)-\(theme).png"))
        try check()
    }
}


final class EmptyStudioPasteboard: PasteboardReading {
    let changeCount = 0
    func stringContent() -> String? { nil }
}
