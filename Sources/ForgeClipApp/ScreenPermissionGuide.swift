import AppKit
import SwiftUI

/// The guide never requests access, activates ForgeClip, or replays a pending capture.
/// Only a button pressed by the user can open Settings or Finder.
@MainActor
final class ScreenPermissionGuide: ObservableObject {
    static let shared = ScreenPermissionGuide()

    enum Step: Equatable { case explanation, setup, granted }
    @Published private(set) var step: Step = .explanation
    @Published private(set) var hint = ""
    private(set) var panel: PassivePanel?
    private var watcher: Task<Void, Never>?
    var isWatching: Bool { watcher != nil }
    let applicationURL: URL
    private let checkAccess: () -> Bool
    private let openURL: (URL) -> Bool

    init(
        applicationURL: URL = Bundle.main.bundleURL,
        checkAccess: @escaping () -> Bool = { CGPreflightScreenCaptureAccess() },
        openURL: @escaping (URL) -> Bool = { NSWorkspace.shared.open($0) }
    ) {
        self.applicationURL = applicationURL
        self.checkAccess = checkAccess
        self.openURL = openURL
    }

    static func settingsURLs(majorVersion: Int) -> [URL] {
        let modern = "com.apple.settings.PrivacySecurity.extension"
        let legacy = "com.apple.preference.security"
        return (majorVersion >= 15 ? [modern, legacy] : [legacy, modern]).compactMap {
            URL(string: "x-apple.systempreferences:\($0)?Privacy_ScreenCapture")
        }
    }

    @discardableResult
    func readyForCapture() -> Bool {
        if checkAccess() {
            dismiss()
            return true
        }
        if step != .setup {
            step = .explanation
            hint = ""
        }
        show()
        return false
    }

    func openSettings() {
        step = .setup
        hint = ""
        let urls = Self.settingsURLs(majorVersion: ProcessInfo.processInfo.operatingSystemVersion.majorVersion)
        if !urls.contains(where: openURL) {
            hint = "请手动打开「系统设置 → 隐私与安全性 → 录屏与系统录音」。"
        }
        show()
    }

    func revealApp() {
        NSWorkspace.shared.activateFileViewerSelecting([applicationURL])
    }

    func checkNow(manual: Bool = true) {
        guard panel != nil, step != .granted else { return }
        if checkAccess() {
            step = .granted
            hint = ""
            scheduleDismissal(seconds: 3)
        } else if manual {
            hint = "还未检测到权限。如果开关已打开，请退出并重新打开 ForgeClip。"
        }
    }

    func dismiss() {
        watcher?.cancel()
        watcher = nil
        panel?.orderOut(nil)
        panel?.contentView = nil
        panel = nil
        step = .explanation
        hint = ""
    }

    private func scheduleDismissal(seconds: Int) {
        watcher?.cancel()
        watcher = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
            self?.dismiss()
        }
    }

    private func show() {
        guard
            let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
                ?? NSScreen.main
        else { return }
        if panel == nil {
            let area = screen.visibleFrame
            let width = min(484, area.width - 24)
            let rect = NSRect(x: (area.midX - width / 2).rounded(), y: area.minY + 14, width: width, height: 182)
            let window = PassivePanel(frame: rect)
            window.isMovableByWindowBackground = true
            let host = NSHostingView(rootView: ScreenPermissionCard(guide: self))
            host.sizingOptions = []
            window.contentView = host
            panel = window
        }
        panel?.orderFrontRegardless()
        watcher?.cancel()
        if step == .explanation {
            scheduleDismissal(seconds: 25)
        } else {
            // The timer only runs while the user is setting up access. No idle polling.
            watcher = Task { [weak self] in
                for _ in 0..<120 {
                    do { try await Task.sleep(for: .seconds(1)) } catch { return }
                    guard let self, self.panel != nil, self.step == .setup else { return }
                    self.checkNow(manual: false)
                    if self.step == .granted { return }
                }
                self?.dismiss()
            }
        }
    }
}

@MainActor
private struct ScreenPermissionCard: View {
    @ObservedObject var guide: ScreenPermissionGuide
    private let accent = Color(red: 0.34, green: 0.33, blue: 0.92)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: guide.step == .granted ? "checkmark.circle.fill" : "viewfinder")
                    .font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(
                        guide.step == .granted ? Color.green : accent, in: RoundedRectangle(cornerRadius: 9))
                Text(title).font(.system(size: 15, weight: .semibold))
                Spacer()
                Button(action: guide.dismiss) {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary).frame(width: 24, height: 24).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("关闭引导")
            }
            switch guide.step {
            case .explanation:
                Text("macOS 要求截图工具获得「屏幕录制」权限。\nForgeClip 只在你截图时读取画面，不录制视频或声音。")
                    .font(.system(size: 13)).lineSpacing(3).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                HStack {
                    Spacer()
                    Button("稍后", action: guide.dismiss).buttonStyle(.plain).padding(.horizontal, 10)
                    primary("打开系统设置", action: guide.openSettings)
                }
            case .setup:
                Text(
                    guide.hint.isEmpty
                        ? "在录屏权限列表中，打开 ForgeClip 旁边的开关。\n找不到它？把下方图标拖进列表，或点「＋」添加。"
                        : guide.hint
                )
                .font(.system(size: 13)).lineSpacing(2).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                HStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: guide.applicationURL.path))
                            .resizable().frame(width: 34, height: 34)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("ForgeClip.app").font(.system(size: 13, weight: .semibold))
                            Text("拖到权限列表").font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right").foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10).frame(height: 50)
                    .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10).stroke(
                            accent.opacity(0.6),
                            style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    )
                    .overlay(ApplicationDragTarget(url: guide.applicationURL))
                    .help(guide.applicationURL.path)
                    Button("在访达中显示", action: guide.revealApp).buttonStyle(.plain).font(.system(size: 12))
                    primary("检查权限") { guide.checkNow() }
                }
            case .granted:
                Text("现在可以截图了。请回到要截取的窗口，重新发起截图。")
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.primary.opacity(0.1), lineWidth: 1))
    }

    private var title: String {
        switch guide.step {
        case .explanation: "截图需要屏幕录制权限"
        case .setup: "允许 ForgeClip 截取屏幕"
        case .granted: "已获得屏幕录制权限"
        }
    }

    private func primary(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).font(.system(size: 13, weight: .medium)).foregroundStyle(.white)
                .padding(.horizontal, 13).frame(height: 32).background(
                    accent, in: RoundedRectangle(cornerRadius: 8))
        }.buttonStyle(.plain)
    }
}

private struct ApplicationDragTarget: NSViewRepresentable {
    let url: URL
    func makeNSView(context: Context) -> ApplicationDragView { ApplicationDragView(url: url) }
    func updateNSView(_ nsView: ApplicationDragView, context: Context) {}
}

@MainActor
final class ApplicationDragView: NSView, NSDraggingSource {
    let url: URL
    private var start: CGPoint?

    init(url: URL) {
        self.url = url
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityLabel("拖动 ForgeClip 到屏幕录制权限列表")
    }
    required init?(coder: NSCoder) { fatalError() }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func mouseDown(with event: NSEvent) { start = event.locationInWindow }
    override func mouseUp(with event: NSEvent) { start = nil }

    func dragItem(at point: CGPoint) -> NSDraggingItem {
        // Write the actual running app URL to the drag pasteboard, never the general clipboard.
        let item = NSDraggingItem(pasteboardWriter: url as NSURL)
        let image = NSWorkspace.shared.icon(forFile: url.path)
        item.setDraggingFrame(NSRect(x: point.x - 24, y: point.y - 24, width: 48, height: 48), contents: image)
        return item
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start, hypot(event.locationInWindow.x - start.x, event.locationInWindow.y - start.y) > 3 else {
            return
        }
        self.start = nil
        let item = dragItem(at: convert(event.locationInWindow, from: nil))
        beginDraggingSession(with: [item], event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext)
        -> NSDragOperation
    {
        [.copy, .link]
    }
}
