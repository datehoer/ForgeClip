import AppKit
import SwiftUI

// Keep the status item outside SwiftUI's scene graph. History refreshes must
// never rebuild the application's menus or replace the status button.
@main
@MainActor
final class ForgeClipDelegate: NSObject, NSApplicationDelegate {
    private static let visibilityKey = "forgeclip.menu.visible"
    private var menu: StatusMenuController?

    static func main() {
        let app = NSApplication.shared
        let delegate = ForgeClipDelegate()
        app.delegate = delegate
        // Match LSBackgroundOnly. Launch Services must not activate an idle
        // instance on reopen. Settings explicitly opts into activation.
        app.setActivationPolicy(.prohibited)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: [Self.visibilityKey: true])
        NSApp.mainMenu = makeMainMenu()
        menu = StatusMenuController(model: ForgeClipAppModel())
        syncVisibility()
        NotificationCenter.default.addObserver(
            self, selector: #selector(syncVisibility), name: UserDefaults.didChangeNotification, object: nil)
    }

    @objc private func syncVisibility() {
        menu?.setVisible(UserDefaults.standard.bool(forKey: Self.visibilityKey))
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !UserDefaults.standard.bool(forKey: Self.visibilityKey) {
            UserDefaults.standard.set(true, forKey: Self.visibilityKey)
        }
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private func makeMainMenu() -> NSMenu {
        let menu = NSMenu()
        let app = NSMenu(title: "ForgeClip")
        app.addItem(withTitle: "退出 ForgeClip", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(withTitle: app.title, action: nil, keyEquivalent: "").submenu = app
        let edit = NSMenu(title: "编辑")
        for (title, selector, key) in [
            ("撤销", "undo:", "z"), ("重做", "redo:", "Z"), ("剪切", "cut:", "x"),
            ("复制", "copy:", "c"), ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a")
        ] {
            edit.addItem(withTitle: title, action: NSSelectorFromString(selector), keyEquivalent: key)
        }
        menu.addItem(withTitle: edit.title, action: nil, keyEquivalent: "").submenu = edit
        return menu
    }
}

@MainActor
final class StatusMenuController: NSObject {
    private let model: ForgeClipAppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()
    private var lastSymbol: String?

    init(model: ForgeClipAppModel) {
        self.model = model
        super.init()
        item.button?.target = self
        item.button?.action = #selector(toggle)
        popover.behavior = .transient
        popover.animates = false
        model.dismissMenu = { [weak self] in self?.close() }
        model.monitoringDidChange = { [weak self] in self?.updateIcon() }
        updateIcon()
    }

    private func updateIcon() {
        let symbol: String
        let description: String
        if let runner = model.runner {
            symbol = runner.status.isRunning ? "clipboard" : "pause.circle"
            description = runner.status.isRunning ? "ForgeClip：监听中" : "ForgeClip：已暂停"
        } else {
            symbol = "exclamationmark.circle"
            description = "ForgeClip：启动失败"
        }
        guard symbol != lastSymbol else { return }
        lastSymbol = symbol
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: description)
            ?? NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: description)
        item.button?.toolTip = description
    }

    func setVisible(_ visible: Bool) {
        guard item.isVisible != visible else { return }
        if !visible { close() }
        item.isVisible = visible
    }

    var isShown: Bool { popover.isShown }

    @objc func toggle() {
        if isShown { close(); return }
        guard let button = item.button, button.window != nil else { return }
        if popover.contentViewController == nil {
            let host = NSHostingController(rootView: MenuBarContentView(model: model))
            host.sizingOptions = []
            popover.contentViewController = host
        }
        let available = button.window?.screen?.visibleFrame.height ?? 720
        let height = model.runner == nil ? 138 : min(655, available - 24)
        popover.contentSize = NSSize(width: ForgeClipMetrics.menuWidth, height: height)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func close() {
        if isShown { popover.close() }
    }
}
