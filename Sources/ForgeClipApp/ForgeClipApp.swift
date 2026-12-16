import AppKit
@preconcurrency import KeyboardShortcuts
import SwiftUI

// Keep the status item outside SwiftUI's scene graph. History refreshes must
// never rebuild the application's menus or replace the status button.
@main
@MainActor
final class ForgeClipDelegate: NSObject, NSApplicationDelegate {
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
        if let text = ProcessInfo.processInfo.environment["FORGECLIP_PREVIOUS_PID"],
           let pid = Int32(text), pid > 1, pid != getpid(),
           let previous = NSRunningApplication(processIdentifier: pid),
           previous.bundleIdentifier == Bundle.main.bundleIdentifier {
            Task {
                for _ in 0..<100 where !previous.isTerminated {
                    try? await Task.sleep(for: .milliseconds(100))
                }
                guard previous.isTerminated else { NSApp.terminate(nil); return }
                startServices()
            }
        } else {
            startServices()
        }
    }

    private func startServices() {
        NSApp.mainMenu = makeMainMenu()
        let model = ForgeClipAppModel()
        menu = StatusMenuController(model: model, mode: Self.preferredMode())
        AutomaticUpdates.start(model: model)
        NotificationCenter.default.addObserver(
            self, selector: #selector(syncMode), name: UserDefaults.didChangeNotification,
            object: UserDefaults.standard)
    }

    private static func preferredMode() -> MenuBarMode {
        MenuBarMode.resolve(
            in: .standard, hasHistoryShortcut: KeyboardShortcuts.Name.showHistoryPanel.shortcut != nil)
    }

    @objc private func syncMode() {
        menu?.apply(Self.preferredMode())
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // Reopening must not activate the app or silently undo the user's hidden mode.
        false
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
            ("复制", "copy:", "c"), ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a"),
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

    private(set) var mode: MenuBarMode = .minimal
    var isVisible: Bool { item.isVisible }
    init(model: ForgeClipAppModel, mode: MenuBarMode = .minimal) {
        self.model = model
        super.init()
        model.menuIsOpen = { [weak self] in self?.isShown == true }
        item.button?.target = self
        item.button?.action = #selector(statusClick)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        popover.behavior = .transient
        popover.animates = false
        model.dismissMenu = { [weak self] in self?.close() }
        model.monitoringDidChange = { [weak self] in self?.updateIcon() }
        NotificationCenter.default.addObserver(
            self, selector: #selector(refreshShortcutLabels), name: .forgeClipShortcutChanged, object: nil)
        apply(mode)
        updateIcon()
    }

    @objc private func refreshShortcutLabels() {
        close()
        popover.contentViewController = nil
    }

    func apply(_ preferred: MenuBarMode) {
        let next: MenuBarMode = model.runner == nil ? .standard : preferred
        guard mode != next else { return }
        close()
        popover.contentViewController = nil
        mode = next
        setVisible(next != .hidden)
        lastSymbol = nil
        updateIcon()
    }

    @objc private func statusClick() {
        let event = NSApp.currentEvent
        let secondary = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
        handleClick(secondary: secondary)
    }

    func handleClick(secondary: Bool) {
        switch mode.action(secondary: secondary) {
        case .capture: model.runCaptureAction(.region)
        case .menu: toggle()
        case .none: break
        }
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
        item.button?.image =
            NSImage(systemSymbolName: symbol, accessibilityDescription: description)
            ?? NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: description)
        item.button?.toolTip = mode == .minimal ? description + " · 左键截图，右键打开菜单" : description
    }

    func setVisible(_ visible: Bool) {
        guard item.isVisible != visible else { return }
        if !visible { close() }
        item.isVisible = visible
    }

    var isShown: Bool { popover.isShown }

    func toggle() {
        guard mode != .hidden else { return }
        if isShown {
            close()
            return
        }
        guard let button = item.button, button.window != nil else { return }
        if mode == .standard { model.historyMenuModel?.refreshQuickItems() }
        if popover.contentViewController == nil {
            let host = NSHostingController(rootView: MenuBarContentView(model: model, mode: mode))
            host.sizingOptions = []
            popover.contentViewController = host
        }
        let height: CGFloat = model.runner == nil ? 138 : (mode == .minimal ? 271 : 318)
        popover.contentSize = NSSize(width: ForgeClipMetrics.menuWidth, height: height)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func close() {
        if isShown { popover.close() }
    }
}
