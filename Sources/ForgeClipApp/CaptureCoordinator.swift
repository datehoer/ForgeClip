import AppKit
import ForgeClipAppSupport
import ForgeClipCore
@preconcurrency import ScreenCaptureKit

enum CaptureMode { case area, record, window, full, previous }

/// Use the same exception for WindowServer hit testing and ScreenCaptureKit pixels.
/// Only the actual settings window qualifies, regardless of its floating level.
struct CaptureWindowPolicy {
    let settingsWindowID: CGWindowID?
    private let ownPID = ProcessInfo.processInfo.processIdentifier

    func excludesFromImage(id: CGWindowID, owner: pid_t?) -> Bool {
        owner == ownPID && id != settingsWindowID
    }

    func canSelect(id: CGWindowID, owner: pid_t, layer: Int) -> Bool {
        if owner == ownPID { return id == settingsWindowID }
        return layer == 0
    }
}

@MainActor
final class CaptureCoordinator: NSObject {
    let output: CaptureOutputPipeline
    private let assets: URL
    private let recording: ScreenRecording
    private var panel: CapturePanel?
    private var request: Task<Void, Never>?
    private var generation = 0
    private var deadline: Task<Void, Never>?
    private var source: SourceApplication?
    private var requester: pid_t?
    private var excluded = false
    private var captureSession: UUID?

    init(path: String, services: ForgeClipAppServices) {
        assets = ForgeClipDatabase.assetsDirectory(forDatabasePath: path)
        output = CaptureOutputPipeline(
            path: path, runner: services.pollingRunner, settings: services.settingsService)
        recording = ScreenRecording(notice: output.notice)
        super.init()
        output.pins.edit = { [weak self] image in self?.edit(image, archive: false) }
        let nc = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.screensDidSleepNotification] {
            nc.addObserver(self, selector: #selector(environmentChanged), name: name, object: nil)
        }
        nc.addObserver(
            self, selector: #selector(appSwitched(_:)), name: NSWorkspace.didActivateApplicationNotification,
            object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(environmentChanged), name: NSApplication.didChangeScreenParametersNotification,
            object: nil)
    }

    @objc private func appSwitched(_ note: Notification) {
        guard let requester, let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
            app.processIdentifier != requester, app.processIdentifier != ProcessInfo.processInfo.processIdentifier
        else { return }
        cancel()
    }

    @objc private func environmentChanged() {
        cancel()
        recording.stop()
        recording.bringToFront()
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

    var canRestartForUpdate: Bool {
        panel == nil && request == nil && !recording.busy && !output.busy && output.pins.panels.isEmpty
    }

    private var activeScreen: NSScreen? {
        NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main
    }

    func start(_ mode: CaptureMode, settingsWindowID: CGWindowID?) {
        guard !recording.busy else {
            recording.bringToFront()
            return
        }
        guard !output.busy else {
            output.notice.show("上一张图片正在处理")
            return
        }
        cancel()
        output.notice.dismiss()
        guard ScreenPermissionGuide.shared.readyForCapture() else { return }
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
        captureSession = output.runner.status.isRunning ? output.runner.session : nil
        excluded = source == nil || SettingsAppExclusionChecker(settingsService: output.settings).isExcluded(source)

        // WindowServer returns the front-to-back hit list without reading any pixels.
        let policy = CaptureWindowPolicy(settingsWindowID: settingsWindowID)
        let top = NSScreen.screens.first?.frame.maxY ?? screenFrame.maxY
        let rows =
            CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        let hits = rows.compactMap { row -> (CGRect, CGWindowID)? in
            guard let layer = row[kCGWindowLayer as String] as? NSNumber,
                let owner = row[kCGWindowOwnerPID as String] as? NSNumber,
                let id = row[kCGWindowNumber as String] as? NSNumber,
                policy.canSelect(id: id.uint32Value, owner: owner.int32Value, layer: layer.intValue),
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
        let ticket = beginRequest()
        request = Task { [weak self] in
            guard let self, generation == ticket else { return }
            do {
                // Take one cursor-free frame before presenting any dimming, outlines or controls.
                let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
                guard generation == ticket else { return }
                guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
                    fail(ticket)
                    return
                }
                let excludedWindows = content.windows.filter {
                    policy.excludesFromImage(id: $0.windowID, owner: $0.owningApplication?.processID)
                }
                let filter = SCContentFilter(display: display, excludingWindows: excludedWindows)
                let config = Self.displayConfiguration(size: local.size, scale: screen.backingScaleFactor)
                let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
                guard generation == ticket else { return }

                let frame = CaptureFrame(image: image, size: local.size)
                let editor = CaptureEditor(snapshot: frame, selected: selected, previous: previous, windows: hits,
                                           recordingSelection: mode == .record) {
                    [weak self] rect in
                    guard let self, generation == ticket else { return }
                    guard let region = try? RecordingRegion(selection: rect, displaySize: local.size,
                                                            scale: screen.backingScaleFactor) else {
                        output.notice.show("录屏区域太小，请放大选区")
                        return
                    }
                    UserDefaults.standard.set(NSStringFromRect(rect), forKey: lastKey)
                    cancel()
                    recording.start(region: region, on: screen, displayID: displayID,
                                    selection: rect.offsetBy(dx: screenFrame.minX, dy: screenFrame.minY))
                }
                var windows = content.windows.compactMap { window -> CapturePrivacy.Window? in
                    let app = window.owningApplication
                    guard !policy.excludesFromImage(id: window.windowID, owner: app?.processID) else { return nil }
                    let box = window.frame
                    let bounds = CGRect(
                        x: box.minX - screenFrame.minX, y: top - box.maxY - screenFrame.minY,
                        width: box.width, height: box.height
                    ).intersection(local)
                    guard !bounds.isEmpty else { return nil }
                    let owner = app.map { SourceApplication(name: $0.applicationName, bundleID: $0.bundleIdentifier) }
                    return .init(bounds: bounds, id: window.windowID, owner: owner)
                }
                // If the hit list and the captured display disagree, cover both sets of bounds.
                let snapshot = CapturePrivacy(windows: windows)
                for (bounds, id) in hits {
                    windows.append(.init(bounds: bounds, id: id, owner: snapshot.owner(of: id)))
                }
                present(editor, on: screen, global: screenFrame, remember: lastKey, archive: true,
                        privacy: CapturePrivacy(windows: windows))
            } catch { fail(ticket) }
        }
    }

    private func beginRequest() -> Int {
        request?.cancel()
        generation += 1
        expireDelayedRequest(generation)
        return generation
    }

    private func chooseWindow(_ id: CGWindowID, on screen: NSScreen) {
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

    static func displayConfiguration(size: CGSize, scale: CGFloat) -> SCStreamConfiguration {
        let config = SCStreamConfiguration()
        config.width = max(1, Int((size.width * scale).rounded()))
        config.height = max(1, Int((size.height * scale).rounded()))
        config.showsCursor = false
        return config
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
        if ScreenPermissionGuide.shared.readyForCapture() {
            output.notice.show("截取失败，请重新选择窗口或重试")
        }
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
        if let owner = window.owningApplication, !owner.bundleIdentifier.isEmpty {
            source = SourceApplication(name: owner.applicationName, bundleID: owner.bundleIdentifier)
            excluded = excluded || SettingsAppExclusionChecker(settingsService: output.settings).isExcluded(source)
        } else {
            excluded = true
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
        guard let screen = activeScreen, !output.busy, !recording.busy else { return }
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
        _ editor: CaptureEditor, on screen: NSScreen, global: CGRect, remember: String?, archive: Bool,
        privacy: CapturePrivacy? = nil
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
            guard let self, let editor else { return }
            let sources: [SourceApplication]?
            let selectedSource: SourceApplication?
            if let privacy {
                sources = privacy.sources(in: rect)
                selectedSource = privacy.owner(of: editor.selectedWindowID)
            } else {
                sources = source.map { [$0] }
                selectedSource = source
            }
            let canArchive = archive && !excluded && sources != nil && captureSession == output.runner.session
            if let remember { UserDefaults.standard.set(NSStringFromRect(rect), forKey: remember) }
            cancel()
            output.submit(
                editor.snapshot, rect: rect, marks: marks, action: action, source: selectedSource,
                position: CGPoint(x: global.minX + rect.midX, y: global.minY + rect.midY),
                archive: canArchive, visibleSources: (sources ?? []) + [source].compactMap { $0 },
                onSuccess: { if archive { CaptureSound.screenshot.play() } })
        }
        editor.install(in: p, imageRect: global.offsetBy(dx: -screenRect.minX, dy: -screenRect.minY))
        deadline?.cancel()
        deadline = nil
        panel = p
        p.orderFrontRegardless()
        p.makeKey()
        p.makeFirstResponder(editor)
    }
}

extension CaptureCoordinator: NSWindowDelegate {
    func windowDidResignKey(_ notification: Notification) {
        guard let window = notification.object as? CapturePanel, window === panel else { return }
        cancel()
    }
}
