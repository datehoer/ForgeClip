import AppKit
import ForgeClipAppSupport
import SwiftUI

/// Owns the settings window so menu bar and floating panel actions can always bring it forward.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?

    func show(model: SettingsEditorModel, databasePath: String) {
        NSApp.setActivationPolicy(.accessory)
        let window = window ?? makeWindow(model: model, databasePath: databasePath)
        if window.isMiniaturized { window.deminiaturize(nil) }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.prohibited)
    }

    func isSettingsWindow(_ candidate: NSWindow) -> Bool {
        window === candidate
    }

    // Fetch the current WindowServer ID at capture time; it may change after a reopen.
    var captureWindowID: CGWindowID? {
        guard let window, window.isVisible, !window.isMiniaturized, window.windowNumber > 0 else { return nil }
        return CGWindowID(exactly: window.windowNumber)
    }

    func makeWindow(model: SettingsEditorModel, databasePath: String) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: ForgeClipMetrics.settingsWidth, height: 540),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView, .resizable],
            backing: .buffered,
            defer: false
        )
        window.delegate = self
        window.title = "ForgeClip 设置"
        window.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        let host = NSHostingController(
            rootView: SettingsView(model: model, databasePath: databasePath)
        )
        host.sizingOptions = []
        window.contentViewController = host
        installStudioChrome(window, size: CGSize(width: ForgeClipMetrics.settingsWidth, height: 540))
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.collectionBehavior = [.moveToActiveSpace]
        window.center()
        self.window = window
        return window
    }
}
