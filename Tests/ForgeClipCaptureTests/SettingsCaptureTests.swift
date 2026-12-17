import AppKit
import Testing

@testable import ForgeClipApp

@MainActor
struct SettingsCaptureTests {
    @Test func onlySettingsIsExemptFromSelfExclusion() {
        let pid = ProcessInfo.processInfo.processIdentifier
        let policy = CaptureWindowPolicy(settingsWindowID: 87)
        let hidden = CaptureWindowPolicy(settingsWindowID: nil)
        for level in [0, NSWindow.Level.floating.rawValue + 1, NSWindow.Level.screenSaver.rawValue - 1] {
            #expect(policy.canSelect(id: 87, owner: pid, layer: level))
            #expect(!policy.canSelect(id: 88, owner: pid, layer: level))
            #expect(!hidden.canSelect(id: 87, owner: pid, layer: level))
        }
        #expect(!policy.excludesFromImage(id: 87, owner: pid))
        #expect(policy.excludesFromImage(id: 88, owner: pid))
        #expect(hidden.excludesFromImage(id: 87, owner: pid))
        #expect(policy.canSelect(id: 90, owner: pid + 1, layer: 0))
        #expect(!policy.canSelect(id: 90, owner: pid + 1, layer: 3))
        #expect(!policy.excludesFromImage(id: 90, owner: pid + 1))
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["FORGECLIP_VERIFY_STUDIO"] == "1"))
    func floatingSettingsWindowCanBeTargeted() async throws {
        _ = NSApplication.shared
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let path = folder.appending(path: "fixture.sqlite").path
        let model = ForgeClipAppModel(
            environment: ["FORGECLIP_DATABASE_PATH": path], startBackgroundServices: false)
        let settings = try #require(model.settingsEditorModel)
        let controller = SettingsWindowController()
        #expect(controller.captureWindowID == nil)
        let window = controller.makeWindow(model: settings, databasePath: path)
        defer {
            window.delegate = nil
            window.orderOut(nil)
            window.close()
        }
        #expect(controller.captureWindowID == nil)
        window.setFrameOrigin(NSPoint(x: -20000, y: -20000))
        window.orderFrontRegardless()
        try await Task.sleep(for: .milliseconds(120))
        let id = try #require(controller.captureWindowID)
        let rows = try #require(CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]])
        let row = try #require(rows.first)
        let owner = try #require((row[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value)
        let layer = try #require((row[kCGWindowLayer as String] as? NSNumber)?.intValue)
        #expect(owner == ProcessInfo.processInfo.processIdentifier)
        #expect(layer > 0)
        let policy = CaptureWindowPolicy(settingsWindowID: id)
        #expect(policy.canSelect(id: id, owner: owner, layer: layer))
        #expect(!policy.excludesFromImage(id: id, owner: owner))

        // The visible settings window must win against an ordinary window underneath.
        let desktop = try sample(2200, 1600)
        let settingsRect = CGRect(origin: CGPoint(x: 80, y: 120), size: window.frame.size)
        let candidates: [(CGRect, CGWindowID, pid_t, Int)] = [
            (desktop.bounds, id + 1, owner, layer + 1),
            (settingsRect, id, owner, layer),
            (desktop.bounds, id + 2, owner + 1, 0),
        ]
        let hits = candidates.filter { policy.canSelect(id: $0.1, owner: $0.2, layer: $0.3) }
            .map { ($0.0, $0.1) }
        let editor = CaptureEditor(snapshot: desktop, selected: nil, previous: nil, windows: hits)
        editor.updateHover(at: CGPoint(x: 240, y: 280))
        #expect(editor.hover == settingsRect)
        editor.updateHover(at: CGPoint(x: 12, y: 20))
        #expect(editor.hover == desktop.bounds)
        window.orderOut(nil)
        #expect(controller.captureWindowID == nil)
    }
}
