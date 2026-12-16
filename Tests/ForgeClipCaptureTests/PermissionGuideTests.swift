import AppKit
import Testing

@testable import ForgeClipApp

@MainActor
struct PermissionGuideTests {
    @Test func permissionAlreadyGranted() {
        let guide = ScreenPermissionGuide(
            checkAccess: { true },
            openURL: { _ in
                Issue.record("Unexpected navigation")
                return false
            })
        #expect(guide.readyForCapture())
        #expect(guide.panel == nil)
        #expect(!guide.isWatching)
    }

    @Test func settingsLinks() {
        for version in [14, 15, 26] {
            let links = ScreenPermissionGuide.settingsURLs(majorVersion: version)
            #expect(links.count == 2)
            #expect(links.allSatisfy { $0.query == "Privacy_ScreenCapture" })
            #expect(
                links.first?.absoluteString.contains(
                    version < 15 ? "preference.security" : "PrivacySecurity.extension") == true)
        }
    }

    private func dragView(in view: NSView) -> ApplicationDragView? {
        if let drag = view as? ApplicationDragView { return drag }
        for child in view.subviews {
            if let found = dragView(in: child) { return found }
        }
        return nil
    }

    private func preview(_ view: NSView, name: String) throws {
        guard let directory = ProcessInfo.processInfo.environment["FORGECLIP_GUIDE_PREVIEW"] else { return }
        view.layoutSubtreeIfNeeded()
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let data = try #require(bitmap.representation(using: .png, properties: [:]))
        try data.write(to: URL(fileURLWithPath: directory).appendingPathComponent("permission-\(name).png"))
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["FORGECLIP_VERIFY_GUIDE"] == "1"))
    func passiveGuideAndDrag() async throws {
        _ = NSApplication.shared
        let previousPolicy = NSApp.activationPolicy()
        NSApp.setActivationPolicy(.prohibited)
        defer { NSApp.setActivationPolicy(previousPolicy) }
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let fixture = URL(
            fileURLWithPath: ProcessInfo.processInfo.environment["FORGECLIP_GUIDE_FIXTURE"]
                ?? "/Applications/ForgeClip.app", isDirectory: true)
        var granted = false
        var opened: [URL] = []
        let guide = ScreenPermissionGuide(
            applicationURL: fixture, checkAccess: { granted },
            openURL: {
                opened.append($0)
                return true
            })
        defer { guide.dismiss() }
        #expect(!guide.readyForCapture())
        let panel = try #require(guide.panel)
        let view = try #require(panel.contentView)
        #expect(!guide.readyForCapture())
        #expect(guide.panel === panel)
        #expect(opened.isEmpty)
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(!panel.canBecomeKey && !panel.canBecomeMain)
        try await Task.sleep(for: .milliseconds(200))
        #expect(panel.isVisible && !panel.isKeyWindow)
        #expect(NSWorkspace.shared.frontmostApplication?.processIdentifier == front)
        try preview(view, name: "intro")
        guide.openSettings()
        try await Task.sleep(for: .milliseconds(200))
        #expect(opened.count == 1)
        #expect(guide.step == .setup)
        try preview(view, name: "setup")
        let drag = try #require(dragView(in: view))
        #expect(drag.bounds.width > 100 && drag.bounds.height >= 45)
        let point = drag.convert(CGPoint(x: drag.bounds.midX, y: drag.bounds.midY), to: view.superview)
        #expect(view.hitTest(point) === drag)
        let item = drag.dragItem(at: .zero)
        let writer = try #require(item.item as? NSPasteboardWriting)
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        #expect(board.writeObjects([writer]))
        let link = try #require(board.string(forType: .fileURL))
        #expect(URL(string: link)?.path == fixture.path)
        guide.checkNow()
        #expect(!guide.hint.isEmpty)
        granted = true
        try await Task.sleep(for: .milliseconds(1100))
        #expect(guide.step == .granted)
        #expect(!panel.isKeyWindow)
        #expect(NSWorkspace.shared.frontmostApplication?.processIdentifier == front)
        guide.dismiss()
        #expect(guide.panel == nil && !guide.isWatching && !panel.isVisible)
        #expect(guide.readyForCapture())
        let fallback = ScreenPermissionGuide(
            checkAccess: { false },
            openURL: {
                opened.append($0)
                return false
            })
        defer { fallback.dismiss() }
        fallback.openSettings()
        #expect(opened.count == 3)
        #expect(!fallback.hint.isEmpty)
    }
}
