import AppKit
import ForgeClipCore
import SwiftUI
import Testing

@testable import ForgeClipApp

struct MenuLifecycleTests {
    @Test func clickRouting() {
        #expect(MenuBarMode.minimal.action(secondary: false) == .capture)
        #expect(MenuBarMode.minimal.action(secondary: true) == .menu)
        for secondary in [false, true] {
            #expect(MenuBarMode.standard.action(secondary: secondary) == .menu)
            #expect(MenuBarMode.hidden.action(secondary: secondary) == .none)
        }
    }

    @Test func persistedModeAndRecovery() throws {
        let domain = "ForgeClip.tests.\(UUID().uuidString)"
        let prefs = try #require(UserDefaults(suiteName: domain))
        defer { prefs.removePersistentDomain(forName: domain) }
        let read = { MenuBarMode.resolve(in: prefs, hasHistoryShortcut: $0) }
        #expect(read(true) == .minimal)
        prefs.set(MenuBarMode.standard.rawValue, forKey: MenuBarMode.defaultsKey)
        #expect(read(false) == .standard)
        prefs.set(MenuBarMode.hidden.rawValue, forKey: MenuBarMode.defaultsKey)
        #expect(read(true) == .hidden)
        #expect(read(false) == .minimal)
        #expect(read(true) == .minimal)
        prefs.removeObject(forKey: MenuBarMode.defaultsKey)
        prefs.set(false, forKey: MenuBarMode.legacyKey)
        #expect(read(true) == .hidden)
        prefs.set("expired", forKey: MenuBarMode.defaultsKey)
        #expect(read(true) == .minimal)
    }

    @MainActor @Test func recentCopiesIgnorePinsAndPreserveSearch() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let path = folder.appending(path: "history.sqlite").path
        let service = ClipService(store: try SQLiteClipStore(path: path), processor: ClipProcessor())
        for i in 0..<5 {
            try service.record(content: "Example \(i)", now: Date(timeIntervalSince1970: Double(i)))
        }
        let first = try #require(service.recent(limit: 5).last)
        _ = try service.setPinned(id: first.id, isPinned: true)
        let model = ForgeClipAppModel(
            environment: ["FORGECLIP_DATABASE_PATH": path], startBackgroundServices: false)
        let history = try #require(model.historyMenuModel)
        history.updateQuery("Example 0")
        history.refreshQuickItems()
        #expect(history.quickItems.map(\.preview) == ["Example 4", "Example 3", "Example 2"])
        #expect(history.query == "Example 0")
        #expect(history.selectedItemID == first.id)
        #expect(history.totalItemCount == 1)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["FORGECLIP_VERIFY_MENU"] == "1"))
    @MainActor func outsideClickDismissesWithoutSwallowingEvent() async throws {
        _ = NSApplication.shared
        let previousPolicy = NSApp.activationPolicy()
        NSApp.setActivationPolicy(.prohibited)
        defer { NSApp.setActivationPolicy(previousPolicy) }
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let model = ForgeClipAppModel(
            environment: ["FORGECLIP_DATABASE_PATH": folder.appending(path: "test.sqlite").path],
            startBackgroundServices: false)
        let menu = StatusMenuController(model: model)
        let target = PassivePanel(frame: NSRect(x: 60, y: 120, width: 50, height: 50))
        let sink = ClickSink()
        target.contentView = sink
        target.orderFrontRegardless()
        defer {
            menu.close()
            menu.setVisible(false)
            target.orderOut(nil)
        }
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        try await Task.sleep(for: .milliseconds(160))
        for (mode, click) in [
            (MenuBarMode.minimal, NSEvent.EventType.leftMouseDown),
            (.minimal, .rightMouseDown), (.standard, .otherMouseDown),
        ] {
            menu.apply(mode)
            menu.handleClick(secondary: true)
            try await Task.sleep(for: .milliseconds(90))
            try #require(menu.isShown)
            #expect(menu.monitorsOutsideClicks)
            let popover = try #require(
                NSApp.windows.first {
                    $0.isVisible && $0.contentViewController?.view is NSHostingView<MenuBarContentView>
                })
            // A mouse-down on the inner margin must not dismiss the menu.
            let inside = try #require(
                NSEvent.mouseEvent(
                    with: .leftMouseDown, location: NSPoint(x: 6, y: 6), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: popover.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            NSApp.sendEvent(inside)
            #expect(menu.isShown && menu.monitorsOutsideClicks)
            let event = try #require(
                NSEvent.mouseEvent(
                    with: click, location: NSPoint(x: 20, y: 20), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: target.windowNumber,
                    context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
            sink.lastClick = nil
            NSApp.sendEvent(event)
            try await Task.sleep(for: .milliseconds(40))
            #expect(!menu.isShown)
            #expect(!menu.monitorsOutsideClicks)
            #expect(sink.lastClick == click)
            #expect(NSWorkspace.shared.frontmostApplication?.processIdentifier == front)
            menu.close()
        }
        menu.apply(.minimal)
        menu.handleClick(secondary: true)
        try #require(menu.isShown)
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        #expect(!menu.isShown && !menu.monitorsOutsideClicks)
        menu.handleClick(secondary: true)
        try #require(menu.isShown)
        menu.handleClick(secondary: true)
        #expect(!menu.isShown && !menu.monitorsOutsideClicks)
    }

    // This test shows the real AppKit menu on a logged-in Mac. Keep it opt-in.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["FORGECLIP_VERIFY_MENU"] == "1"))
    @MainActor func menuReopensWithHistory() async throws {
        _ = NSApplication.shared
        let previousPolicy = NSApp.activationPolicy()
        NSApp.setActivationPolicy(.prohibited)
        defer { NSApp.setActivationPolicy(previousPolicy) }
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let path = folder.appending(path: "menu.sqlite").path
        let service = ClipService(store: try SQLiteClipStore(path: path), processor: ClipProcessor())
        for i in 0..<80 { try service.record(content: "ForgeClip test row \(i)") }
        let model = ForgeClipAppModel(
            environment: ["FORGECLIP_DATABASE_PATH": path], startBackgroundServices: false)
        let history = try #require(model.historyMenuModel)
        let menu = StatusMenuController(model: model)
        defer {
            menu.close()
            menu.setVisible(false)
        }
        try await Task.sleep(for: .milliseconds(200))
        let process = ProcessInfo.processInfo.processIdentifier
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        func inspectMenu(_ mode: MenuBarMode) throws {
            let candidate = NSApp.windows.first {
                $0.isVisible && $0.contentViewController?.view is NSHostingView<MenuBarContentView>
            }
            guard let view = candidate?.contentViewController?.view else { return }
            view.layoutSubtreeIfNeeded()
            #expect(view.bounds.width >= 330)
            if ProcessInfo.processInfo.environment["FORGECLIP_RENDER_MENUS"] == "1" {
                let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
                view.cacheDisplay(in: view.bounds, to: bitmap)
                let data = try #require(bitmap.representation(using: .png, properties: [:]))
                try data.write(to: URL(fileURLWithPath: ".local/\(mode.rawValue)-menu.png"))
            }
        }
        #expect(menu.mode == .minimal)
        menu.handleClick(secondary: true)
        try await Task.sleep(for: .milliseconds(160))
        #expect(menu.isShown && history.quickItems.isEmpty)
        try inspectMenu(.minimal)
        menu.apply(.hidden)
        #expect(!menu.isVisible && !menu.isShown && !menu.monitorsOutsideClicks)
        menu.handleClick(secondary: false)
        #expect(!menu.isShown)
        menu.apply(.standard)
        #expect(menu.isVisible)
        try await Task.sleep(for: .milliseconds(150))
        var unchanged = 0
        for i in 0..<10 {
            menu.handleClick(secondary: false)
            try await Task.sleep(for: .milliseconds(150))
            try #require(menu.isShown)
            #expect(history.quickItems.count == 3)
            let current = NSWorkspace.shared.frontmostApplication?.processIdentifier
            #expect(current != process)
            if current == front { unchanged += 1 }
            if i == 0 {
                try inspectMenu(.standard)
                let cpu = clock()
                try await Task.sleep(for: .seconds(2))
                let seconds = Double(clock() - cpu) / Double(CLOCKS_PER_SEC)
                print("Open menu, 2s CPU time: \(seconds)s")
                #expect(seconds < 1.0)
            }
            if i.isMultiple(of: 2) { menu.toggle() } else { model.dismissMenu?() }
            try await Task.sleep(for: .milliseconds(55))
            #expect(!menu.isShown)
        }
        menu.apply(.hidden)
        model.toggleHistoryPanel()
        try await Task.sleep(for: .milliseconds(180))
        #expect(model.historyPanelModel?.isPresented == true)
        #expect(NSWorkspace.shared.frontmostApplication?.processIdentifier != process)
        model.toggleHistoryPanel()
        #expect(model.historyPanelModel?.isPresented == false)
        menu.apply(.minimal)
        #expect(menu.isVisible)
        print("Same frontmost app in \(unchanged)/10 menu checks")
    }
}

@MainActor
private final class ClickSink: NSView {
    var lastClick: NSEvent.EventType?
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { lastClick = event.type }
    override func rightMouseDown(with event: NSEvent) { lastClick = event.type }
    override func otherMouseDown(with event: NSEvent) { lastClick = event.type }
}
