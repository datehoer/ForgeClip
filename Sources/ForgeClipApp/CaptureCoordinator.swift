import AppKit
import ForgeClipAppSupport
import ForgeClipCore
@preconcurrency import ScreenCaptureKit

enum CaptureMode { case area, window, full, previous }

@MainActor
final class CaptureCoordinator: NSObject {
    let output: CaptureOutputPipeline
    private let assets: URL
    private var panel: CapturePanel?
    private var request: Task<Void, Never>?
    private var generation = 0
    private var deadline: Task<Void, Never>?
    private var source: SourceApplication?
    private var requester: pid_t?
    private var excluded = false

    init(path: String, services: ForgeClipAppServices) {
        assets = ForgeClipDatabase.assetsDirectory(forDatabasePath: path)
        output = CaptureOutputPipeline(
            path: path, runner: services.pollingRunner, settings: services.settingsService)
        super.init()
        output.pins.edit = { [weak self] image in self?.edit(image, archive: false) }
        let nc = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.screensDidSleepNotification] {
            nc.addObserver(self, selector: #selector(cancel), name: name, object: nil)
        }
        nc.addObserver(
            self, selector: #selector(appSwitched(_:)), name: NSWorkspace.didActivateApplicationNotification,
            object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(cancel), name: NSApplication.didChangeScreenParametersNotification,
            object: nil)
    }

    @objc private func appSwitched(_ note: Notification) {
        guard let requester, let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
            app.processIdentifier != requester, app.processIdentifier != ProcessInfo.processInfo.processIdentifier
        else { return }
        cancel()
    }

    @objc func cancel() {
        generation += 1
        deadline?.cancel()
        deadline = nil
        request?.cancel()
        request = nil
        requester = nil
        // No explicit reactivation. AppKit returns keyboard ownership when a
        // nonactivating panel is ordered out, even if the user switched apps.
        let closing = panel
        panel = nil
        closing?.orderOut(nil)
        closing?.contentView = nil
    }

    private var activeScreen: NSScreen? {
        NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main
    }

    func start(_ mode: CaptureMode) {
        guard !output.busy else {
            output.notice.show("上一张图片正在处理")
            return
        }
        cancel()
        output.notice.dismiss()
        guard CGPreflightScreenCaptureAccess() else {
            if !UserDefaults.standard.bool(forKey: "capture.requested") {
                UserDefaults.standard.set(true, forKey: "capture.requested")
                CGRequestScreenCaptureAccess()
            }
            output.notice.show("请在系统设置的屏幕录制中允许 ForgeClip，然后再试")
            return
        }
        guard let screen = activeScreen,
            let displayID = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?
                .uint32Value
        else { return }
        let screenFrame = screen.frame
        let local = CGRect(origin: .zero, size: screenFrame.size)
        let lastKey = "capture.rect.\(displayID)"
        let previous = UserDefaults.standard.string(forKey: lastKey).map(NSRectFromString)
            .flatMap { local.contains($0) && $0.width >= 2 && $0.height >= 2 ? $0 : nil }
        requester = NSWorkspace.shared.frontmostApplication?.processIdentifier
        source = WorkspaceSourceApplicationProvider().currentSourceApplication()
        excluded = SettingsAppExclusionChecker(settingsService: output.settings).isExcluded(source)

        // WindowServer returns the front-to-back hit list without reading any pixels.
        let top = NSScreen.screens.first?.frame.maxY ?? screenFrame.maxY
        let rows =
            CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        let hits = rows.compactMap { row -> (CGRect, CGWindowID)? in
            guard (row[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                (row[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value
                    != ProcessInfo.processInfo.processIdentifier,
                let id = row[kCGWindowNumber as String] as? NSNumber,
                let raw = row[kCGWindowBounds as String] as? NSDictionary,
                let box = CGRect(dictionaryRepresentation: raw), box.width > 4, box.height > 4
            else { return nil }
            let rect = CGRect(
                x: box.minX - screenFrame.minX, y: top - box.maxY - screenFrame.minY,
                width: box.width, height: box.height
            ).intersection(local)
            return rect.isEmpty ? nil : (rect, id.uint32Value)
        }
        let pointer = NSEvent.mouseLocation
        let point = CGPoint(x: pointer.x - screenFrame.minX, y: pointer.y - screenFrame.minY)
        if mode == .window, let id = hits.first(where: { $0.0.contains(point) })?.1 {
            chooseWindow(id, on: screen)
            return
        }
        let selected = mode == .full ? local : (mode == .previous ? previous : nil)
        let editor = CaptureEditor(
            liveSize: local.size, scale: screen.backingScaleFactor,
            selected: selected, previous: previous, windows: hits)
        editor.choseWindow = { [weak self] id in self?.chooseWindow(id, on: screen) }
        editor.frameRequested = { [weak self, weak editor] rect in
            guard let self, let editor else { return }
            self.fetchRegion(rect, display: displayID, screen: screen, editor: editor)
        }
        present(editor, on: screen, global: screenFrame, remember: lastKey, archive: true)
    }

    private func beginRequest() -> Int {
        request?.cancel()
        generation += 1
        expireDelayedRequest(generation)
        return generation
    }

    private func chooseWindow(_ id: CGWindowID, on screen: NSScreen) {
        let old = panel
        panel = nil
        old?.orderOut(nil)
        old?.contentView = nil
        let ticket = beginRequest()
        request = Task { [weak self] in
            guard let self else { return }
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
                guard generation == ticket else { return }
                guard let window = content.windows.first(where: { $0.windowID == id }) else {
                    fail(ticket)
                    return
                }
                try await capture(window, ticket: ticket, screen: screen)
            } catch { fail(ticket) }
        }
    }

    static func regionConfiguration(_ rect: CGRect, displayHeight: CGFloat, scale: CGFloat) -> SCStreamConfiguration
    {
        let config = SCStreamConfiguration()
        // AppKit uses a bottom-left origin. ScreenCaptureKit uses display-local, top-left points.
        config.sourceRect = CGRect(
            x: rect.minX, y: displayHeight - rect.maxY, width: rect.width, height: rect.height)
        config.width = max(1, Int((rect.width * scale).rounded()))
        config.height = max(1, Int((rect.height * scale).rounded()))
        config.showsCursor = false
        return config
    }

    private func fetchRegion(_ rect: CGRect, display id: CGDirectDisplayID, screen: NSScreen, editor: CaptureEditor)
    {
        let ticket = beginRequest()
        request = Task { [weak self, weak editor] in
            guard let self else { return }
            do {
                // Coalesce keyboard repeats. A held arrow should not build a queue of screenshots.
                try await Task.sleep(for: .milliseconds(16))
                let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
                guard generation == ticket, let editor else { return }
                let mine = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
                guard let display = content.displays.first(where: { $0.displayID == id }),
                    let panelID = panel?.windowNumber
                else {
                    fail(ticket)
                    return
                }
                let filter: SCContentFilter
                if !mine.isEmpty {
                    filter = SCContentFilter(display: display, excludingApplications: mine, exceptingWindows: [])
                } else {
                    // Background agents may be absent from the application list.
                    let ownWindows = content.windows.filter {
                        Int($0.windowID) == panelID
                            || $0.owningApplication?.processID == ProcessInfo.processInfo.processIdentifier
                    }
                    guard ownWindows.contains(where: { Int($0.windowID) == panelID }) else {
                        fail(ticket)
                        return
                    }
                    filter = SCContentFilter(display: display, excludingWindows: ownWindows)
                }
                let config = Self.regionConfiguration(
                    rect, displayHeight: screen.frame.height, scale: screen.backingScaleFactor)
                let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
                guard generation == ticket, panel?.editor === editor else { return }
                deadline?.cancel()
                deadline = nil
                editor.receive(CaptureFrame(image: image, size: rect.size, origin: rect.origin))
            } catch { fail(ticket) }
        }
    }

    private func expireDelayedRequest(_ ticket: Int) {
        deadline?.cancel()
        deadline = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, let self, self.generation == ticket else { return }
            self.fail(ticket)
        }
    }

    private func fail(_ ticket: Int) {
        guard ticket == generation else { return }
        cancel()
        output.notice.show("截取失败，请检查屏幕录制权限或重新选择窗口")
    }

    private func capture(_ window: SCWindow, ticket: Int, screen: NSScreen) async throws {
        let config = SCStreamConfiguration()
        let filter = SCContentFilter(desktopIndependentWindow: window)
        config.width = max(1, Int(filter.contentRect.width * CGFloat(filter.pointPixelScale)))
        config.height = max(1, Int(filter.contentRect.height * CGFloat(filter.pointPixelScale)))
        config.showsCursor = false
        config.ignoreShadowsSingleWindow = true
        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        guard ticket == generation else { return }
        if let owner = window.owningApplication {
            source = SourceApplication(name: owner.applicationName, bundleID: owner.bundleIdentifier)
            excluded = excluded || SettingsAppExclusionChecker(settingsService: output.settings).isExcluded(source)
        }
        presentImage(image, screen: screen, archive: true)
    }

    func pinClipboard() {
        guard let data = NSPasteboard.general.data(forType: .png) ?? NSPasteboard.general.data(forType: .tiff)
        else {
            output.notice.show("剪贴板中没有图片")
            return
        }
        Task {
            let image = await Task.detached(priority: .userInitiated) { () -> CGImage? in
                guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
                return CGImageSourceCreateImageAtIndex(
                    src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
            }.value
            if let image { output.pins.add(image) } else { output.notice.show("无法读取图片") }
        }
    }

    func pinHistory(_ item: HistoryMenuItem) {
        guard let json = item.metadataJSON, let meta = try? ImageClipMetadata(jsonString: json),
            !meta.relativePath.hasPrefix("/"), !meta.relativePath.split(separator: "/").contains("..")
        else { return }
        let url = assets.appendingPathComponent(meta.relativePath)
        Task {
            let image = await Task.detached(priority: .userInitiated) { CaptureCodec.load(url) }.value
            if let image { output.pins.add(image) } else { output.notice.show("找不到这张历史图片") }
        }
    }

    private func edit(_ image: CGImage, archive: Bool) {
        guard let screen = activeScreen, !output.busy else { return }
        cancel()
        requester = NSWorkspace.shared.frontmostApplication?.processIdentifier
        source = nil
        excluded = false
        presentImage(image, screen: screen, archive: archive)
    }

    private func presentImage(_ image: CGImage, screen: NSScreen, archive: Bool) {
        let area = screen.visibleFrame
        let ratio = min(
            1 / screen.backingScaleFactor, area.width * 0.9 / CGFloat(image.width),
            area.height * 0.84 / CGFloat(image.height))
        let size = CGSize(width: CGFloat(image.width) * ratio, height: CGFloat(image.height) * ratio)
        let frame = CaptureFrame(image: image, size: size)
        let editor = CaptureEditor(snapshot: frame, selected: frame.bounds, previous: nil, windows: [])
        let global = CGRect(
            x: area.midX - size.width / 2, y: area.midY - size.height / 2,
            width: size.width, height: size.height)
        present(editor, on: screen, global: global, remember: nil, archive: archive)
    }

    private func present(
        _ editor: CaptureEditor, on screen: NSScreen, global: CGRect, remember: String?, archive: Bool
    ) {
        guard requester == NSWorkspace.shared.frontmostApplication?.processIdentifier else {
            cancel()
            return
        }
        let screenRect = screen.frame
        let p = CapturePanel(
            contentRect: screenRect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        p.level = .init(rawValue: NSWindow.Level.screenSaver.rawValue - 1)
        p.isReleasedWhenClosed = false
        p.isRestorable = false
        p.hidesOnDeactivate = false
        p.acceptsMouseMovedEvents = true
        p.delegate = self
        p.collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace, .ignoresCycle, .transient]
        p.isOpaque = false
        p.hasShadow = false
        p.backgroundColor = NSColor.black.withAlphaComponent(0.01)
        editor.cancelled = { [weak self] in self?.cancel() }
        editor.completed = { [weak self, weak editor] rect, marks, action in
            guard let self, let frame = editor?.snapshot else { return }
            if let remember { UserDefaults.standard.set(NSStringFromRect(rect), forKey: remember) }
            cancel()
            output.submit(
                frame, rect: rect, marks: marks, action: action, source: source,
                position: CGPoint(x: global.minX + rect.midX, y: global.minY + rect.midY),
                archive: archive && !excluded)
        }
        editor.install(in: p, imageRect: global.offsetBy(dx: -screenRect.minX, dy: -screenRect.minY))
        deadline?.cancel()
        deadline = nil
        panel = p
        p.orderFrontRegardless()
        p.makeKey()
        p.makeFirstResponder(editor)
        editor.requestSelectionIfNeeded()
    }
}

extension CaptureCoordinator: NSWindowDelegate {
    func windowDidResignKey(_ notification: Notification) {
        guard let window = notification.object as? CapturePanel, window === panel else { return }
        cancel()
    }
}
