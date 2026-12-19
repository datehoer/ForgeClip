import AppKit
@preconcurrency import AVFoundation
@preconcurrency import ScreenCaptureKit
import SwiftUI

@MainActor
final class ScreenRecording: NSObject, ObservableObject, SCStreamDelegate {
    enum Phase: Equatable {
        case idle, options, permissionDenied, starting, recording(Date), paused(TimeInterval), finishing, chooseFormat, exporting(RecordingFormat), confirmDiscard
    }

    @Published private(set) var phase = Phase.idle
    @Published var audio = RecordingAudio()
    @Published private(set) var transitioning = false
    @Published private(set) var changing = Set<RecordingWriter.Source>()
    private var filter: SCContentFilter?
    private var silenceTask: Task<Void, Never>?
    private var pending: (RecordingRegion, CGDirectDisplayID)?
    private var microphone: RecordingMicrophone?
    var busy: Bool { phase != .idle }
    private let notice: CaptureNotice
    private var controls: PassivePanel?
    private var border: PassivePanel?
    private var stream: SCStream?
    private var writer: RecordingWriter?
    private var movie: URL?

    init(notice: CaptureNotice) {
        self.notice = notice
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(cleanup),
            name: NSApplication.willTerminateNotification, object: nil)
    }

    func start(region: RecordingRegion, on screen: NSScreen, displayID: CGDirectDisplayID, selection: CGRect) {
        guard !busy else { return }
        pending = (region, displayID)
        audio = RecordingAudio(defaults: .standard)
        phase = .options
        showControls(screen: screen, selection: selection)
    }

    func selectAudio() {
        if phase == .permissionDenied { phase = .options }
    }

    func begin() {
        guard phase == .options, let (region, displayID) = pending else { return }
        let selected = audio
        phase = .starting
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ForgeClip-\(UUID()).mp4")
        movie = url
        Task {
            do {
                guard movie == url else { return }
                if selected.microphone {
                    let allowed = await AVCaptureDevice.requestAccess(for: .audio)
                    guard movie == url else { return }
                    guard allowed else {
                        movie = nil
                        phase = .permissionDenied
                        return
                    }
                }
                let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
                guard movie == url, phase == .starting else { return }
                guard let display = content.displays.first(where: { $0.displayID == displayID }),
                      let own = content.applications.first(where: { $0.processID == getpid() })
                else { throw RecordingError.invalidRegion }
                let filter = SCContentFilter(display: display, excludingApplications: [own], exceptingWindows: [])
                let output = try RecordingWriter(url: url, region: region, audio: selected) { [weak self] in
                    Task { @MainActor in
                        guard let self, self.movie == url else { return }
                        self.stop()
                    }
                }
                self.filter = filter
                let capture = try makeStream(filter, region, output)
                writer = output
                stream = capture
                await CaptureSound.beforeRecording()
                guard movie == url else { return }
                if selected.microphone {
                    let mic = RecordingMicrophone()
                    microphone = mic
                    do { try await mic.start(writer: output) }
                    catch { throw RecordingError.microphone }
                    guard movie == url else { await mic.stop(); return }
                }
                try await capture.startCapture()
                guard movie == url, phase == .starting else {
                    try? await capture.stopCapture()
                    return
                }
                phase = .recording(Date())
                // Keep long muted intervals bounded even when the desktop is static.
                silenceTask = Task {
                    while !Task.isCancelled {
                        do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
                        output.advanceMutedAudio(to: CMClockGetTime(CMClockGetHostTimeClock()))
                    }
                }
            } catch {
                guard movie == url else { return }
                if let microphone { await microphone.stop() }
                guard movie == url else { return }
                cleanup()
                if case RecordingError.microphone = error {
                    notice.show("麦克风不可用，请检查输入设备或关闭麦克风后重试")
                } else {
                    notice.show("录屏启动失败，请检查屏幕录制权限和选区")
                }
            }
        }
    }

    private var now: CMTime { CMClockGetTime(CMClockGetHostTimeClock()) }

    private func makeStream(_ filter: SCContentFilter, _ region: RecordingRegion,
                            _ writer: RecordingWriter) throws -> SCStream {
        let capture = SCStream(filter: filter, configuration: region.configuration(audio: audio), delegate: self)
        try capture.addStreamOutput(writer, type: .screen, sampleHandlerQueue: writer.queue)
        // Register the receiver once. The configuration controls whether the OS sends any audio.
        try capture.addStreamOutput(writer, type: .audio, sampleHandlerQueue: writer.queue)
        return capture
    }

    nonisolated func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor [weak self] in
            guard let self, self.stream === stream else { return }
            self.stop()
        }
    }

    func pause() {
        guard case .recording(let start) = phase, let stream, let writer else { return }
        writer.pause(at: now)
        phase = .paused(max(0, Date().timeIntervalSince(start)))
        border?.contentView?.layer?.borderColor = NSColor.systemOrange.cgColor
        transitioning = true
        changing.removeAll()
        self.stream = nil
        let mic = microphone
        microphone = nil
        Task {
            await mic?.stop()
            try? await stream.stopCapture()
            guard self.writer === writer else { return }
            transitioning = false
        }
    }

    func resume() {
        guard case .paused(let elapsed) = phase, !transitioning, changing.isEmpty,
              let writer, let filter, let (region, _) = pending else { return }
        transitioning = true
        Task {
            defer { if self.writer === writer { transitioning = false } }
            guard case .paused = phase, self.writer === writer else { return }
            do {
                let capture = try makeStream(filter, region, writer)
                if audio.microphone {
                    let mic = RecordingMicrophone()
                    microphone = mic
                    do { try await mic.start(writer: writer) }
                    catch {
                        guard case .paused = phase, self.writer === writer else { return }
                        audio.microphone = false
                        microphone = nil
                        notice.show("麦克风不可用，已关闭。请再次点继续")
                        return
                    }
                    guard case .paused = phase, self.writer === writer else { await mic.stop(); return }
                }
                stream = capture
                let date = Date()
                writer.resume(at: now, audio: audio)
                try await capture.startCapture()
                guard stream === capture, case .paused = phase else {
                    try? await capture.stopCapture()
                    return
                }
                border?.contentView?.layer?.borderColor = NSColor.systemRed.cgColor
                phase = .recording(date.addingTimeInterval(-elapsed))
            } catch {
                guard self.writer === writer, case .paused = phase else { return }
                notice.show("无法继续录制，可导出已录内容")
                stop()
            }
        }
    }

    func toggle(_ source: RecordingWriter.Source) {
        guard !transitioning, !changing.contains(source), let writer else { return }
        let live: Bool
        switch phase {
        case .recording: live = true
        case .paused: live = false
        default: return
        }
        let capture = stream
        changing.insert(source)
        Task {
            // A permission sheet or a device change can outlive the recording or a pause.
            @MainActor func current() -> Bool {
                self.writer === writer && self.stream === capture && changing.contains(source)
            }
            defer { if current() { changing.remove(source) } }
            guard current() else { return }
            switch source {
            case .system:
                let enabled = !audio.system
                if live, let capture, let (region, _) = pending {
                    var next = audio
                    next.system = enabled
                    if !enabled {
                        writer.setEnabled(.system, false, at: now)
                        audio.system = false
                    }
                    do {
                        try await capture.updateConfiguration(region.configuration(audio: next))
                    } catch {
                        guard current() else { return }
                        notice.show("系统声音切换失败，已静音")
                        return
                    }
                    guard current() else { return }
                    if enabled { writer.setEnabled(.system, true, at: now) }
                }
                audio.system = enabled
            case .microphone:
                if audio.microphone {
                    writer.setEnabled(.microphone, false, at: now)
                    audio.microphone = false
                    let mic = microphone
                    microphone = nil
                    await mic?.stop()
                    return
                }
                let allowed = await AVCaptureDevice.requestAccess(for: .audio)
                guard current() else { return }
                guard allowed else {
                    notice.show("请在系统设置的「隐私与安全性 → 麦克风」中允许 ForgeClip")
                    return
                }
                if live {
                    let mic = RecordingMicrophone()
                    microphone = mic
                    do { try await mic.start(writer: writer) }
                    catch {
                        guard current() else { return }
                        microphone = nil
                        notice.show("麦克风不可用，请检查输入设备")
                        return
                    }
                    guard current() else { await mic.stop(); return }
                    writer.setEnabled(.microphone, true, at: now)
                }
                audio.microphone = true
            }
        }
    }

    func stop() {
        if phase == .options || phase == .permissionDenied || phase == .starting {
            if let microphone { Task { await microphone.stop() } }
            cleanup()
            return
        }
        guard let writer else { return }
        switch phase {
        case .recording, .paused: break
        default: return
        }
        let stream = self.stream
        self.stream = nil
        silenceTask?.cancel()
        silenceTask = nil
        let end = CMClockGetTime(CMClockGetHostTimeClock())
        changing.removeAll()
        writer.stopAcceptingSamples()
        phase = .finishing
        border?.orderOut(nil)
        border = nil
        Task {
            await microphone?.stop()
            microphone = nil
            try? await stream?.stopCapture()
            CaptureSound.stop.play()
            self.stream = nil
            self.writer = nil
            do {
                let missing = try await writer.finish(at: end)
                if !missing.isEmpty {
                    let names = missing.map { $0 == .system ? "系统声音" : "麦克风" }.sorted().joined(separator: "和")
                    notice.show("未收到" + names + "的音频，仍可导出画面")
                }
                let preferences = pending?.0.preferences
                var hasAudio = false
                if preferences?.format == .gif, let movie {
                    // Never discard audio through a default GIF export, even after muting.
                    let tracks = try? await AVURLAsset(url: movie).loadTracks(withMediaType: .audio)
                    hasAudio = tracks?.isEmpty != true
                }
                phase = .chooseFormat
                bringToFront()
                if let format = preferences?.automaticFormat(hasAudio: hasAudio) { export(format) }
            } catch {
                cleanup()
                notice.show("未能生成录屏，请检查磁盘空间后重试")
            }
        }
    }

    func export(_ format: RecordingFormat) {
        guard phase == .chooseFormat, let movie else { return }
        phase = .exporting(format)
        let destination = CaptureDestination(recording: true)
        let gifSize = pending?.0.preferences.gifSize ?? 960
        Task {
            do {
                let url = try await format.export(movie: movie, destination: destination, gifSize: gifSize)
                cleanup()
                notice.show("已保存到 " + url.deletingLastPathComponent().lastPathComponent + " / " + url.lastPathComponent)
            } catch {
                phase = .chooseFormat
                notice.show("导出失败，录屏仍保留。请检查截图目录或换一种格式重试")
            }
        }
    }

    func discard() {
        switch phase {
        case .chooseFormat: phase = .confirmDiscard
        case .confirmDiscard: cleanup()
        default: break
        }
    }

    func keep() {
        if phase == .confirmDiscard { phase = .chooseFormat }
    }

    @objc private func cleanup() {
        border?.orderOut(nil)
        border = nil
        controls?.orderOut(nil)
        controls?.contentView = nil
        controls = nil
        microphone = nil
        pending = nil
        filter = nil
        changing.removeAll()
        transitioning = false
        silenceTask?.cancel()
        silenceTask = nil
        stream = nil
        writer = nil
        if let movie { try? FileManager.default.removeItem(at: movie) }
        movie = nil
        phase = .idle
    }

    func bringToFront() {
        guard let controls else { return }
        if !NSScreen.screens.contains(where: { $0.visibleFrame.contains(controls.frame) }),
           let area = NSScreen.main?.visibleFrame {
            controls.setFrameOrigin(CGPoint(x: area.midX - controls.frame.width / 2, y: area.minY + 54))
        }
        controls.orderFrontRegardless()
    }

    private func showControls(screen: NSScreen, selection: CGRect) {
        let outline = PassivePanel(frame: selection.insetBy(dx: -1, dy: -1))
        outline.ignoresMouseEvents = true
        outline.hasShadow = false
        outline.level = .statusBar
        outline.contentView?.wantsLayer = true
        outline.contentView?.layer?.borderColor = NSColor.systemRed.cgColor
        outline.contentView?.layer?.borderWidth = 1
        outline.orderFrontRegardless()
        border = outline

        let size = CGSize(width: 312, height: 48)
        let area = screen.visibleFrame
        let y = selection.minY - size.height - 12
        let position = y >= area.minY ? y : (selection.maxY + size.height + 12 <= area.maxY
            ? selection.maxY + 12 : area.minY + 20)
        let rect = DesktopPins.centered(size, at: CGPoint(x: selection.midX, y: position + size.height / 2), in: area)
        let panel = PassivePanel(frame: rect)
        panel.level = .statusBar
        panel.isMovableByWindowBackground = true
        panel.contentView = RecordingControlsHost(rootView: RecordingControls(session: self))
        panel.orderFrontRegardless()
        controls = panel
    }
}

private final class RecordingControlsHost: NSHostingView<RecordingControls> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

struct RecordingControls: View {
    @ObservedObject var session: ScreenRecording

    var body: some View { controls(for: session.phase) }

    private func audioToggle(_ title: String, icon: String, off: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 4) {
                Image(systemName: isOn.wrappedValue ? icon : off).frame(width: 17)
                Text(title)
            }
            .font(.system(size: 12, weight: .medium))
        }
        .toggleStyle(.button)
        .tint(isOn.wrappedValue ? .indigo : .gray)
        .accessibilityLabel(title)
        .help(title == "系统声音" ? "包括选区外应用播放的声音" : "使用系统默认输入设备")
    }

    nonisolated static func elapsedLabel(_ elapsed: TimeInterval) -> String {
        let seconds = Int(elapsed)
        if seconds < 3600 { return String(format: "%d:%02d", seconds / 60, seconds % 60) }
        return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }

    private func liveAudio(_ source: RecordingWriter.Source, title: String, isOn: Bool,
                           icon: String, off: String) -> some View {
        let action = (isOn ? "关闭" : "开启") + title
        return Button { session.toggle(source) } label: {
            Image(systemName: isOn ? icon : off)
                .foregroundStyle(isOn ? Color.white : Color.secondary)
                .frame(width: 32, height: 30)
                .background(isOn ? Color.indigo.opacity(0.55) : Color.white.opacity(0.06),
                            in: RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain).help(action).accessibilityLabel(action)
        .disabled(session.transitioning || session.changing.contains(source))
    }

    private func liveControls(paused: Bool, timer: Text) -> some View {
        HStack(spacing: 8) {
            Circle().fill(paused ? Color.orange : .red).frame(width: 8, height: 8)
            timer.monospacedDigit().frame(width: 64, alignment: .leading)
                .foregroundStyle(paused ? Color.orange : .white)
            liveAudio(.system, title: "系统声音", isOn: session.audio.system,
                      icon: "speaker.wave.2.fill", off: "speaker.slash")
            liveAudio(.microphone, title: "麦克风", isOn: session.audio.microphone,
                      icon: "mic.fill", off: "mic.slash")
            Divider().frame(height: 18)
            Button {
                if paused { session.resume() } else { session.pause() }
            } label: {
                Label(paused ? "继续" : "暂停", systemImage: paused ? "play.fill" : "pause.fill")
                    .frame(width: 70, height: 30)
                    .background(paused ? Color.indigo : Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
            }.buttonStyle(.plain).disabled(session.transitioning || (paused && !session.changing.isEmpty))
            Button(action: session.stop) {
                Image(systemName: "stop.fill")
                    .frame(width: 34, height: 30)
                    .background(Color.red, in: RoundedRectangle(cornerRadius: 7))
            }.buttonStyle(.plain).accessibilityLabel("停止录制").help("停止录制并导出")
        }
    }

    func controls(for phase: ScreenRecording.Phase) -> some View {
        HStack(spacing: 12) {
            switch phase {
            case .idle: EmptyView()
            case .options:
                HStack(spacing: 6) {
                    audioToggle("系统声音", icon: "speaker.wave.2.fill", off: "speaker.slash.fill", isOn: $session.audio.system)
                    audioToggle("麦克风", icon: "mic.fill", off: "mic.slash.fill", isOn: $session.audio.microphone)
                    Button("开始录制", action: session.begin).buttonStyle(.borderedProminent).tint(.red)
                    Button(action: session.stop) {
                        Image(systemName: "xmark").frame(width: 20, height: 26)
                    }.buttonStyle(.plain).accessibilityLabel("取消录屏")
                }
            case .permissionDenied:
                Text("未获麦克风权限")
                Button("打开设置") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
                        NSWorkspace.shared.open(url)
                    }
                }
                Button("返回", action: session.selectAudio)
            case .starting:
                Text("正在准备录屏…")
                Button("取消", action: session.stop)
            case .recording(let start):
                liveControls(paused: false, timer: Text(start, style: .timer))
            case .paused(let elapsed):
                liveControls(paused: true, timer: Text(Self.elapsedLabel(elapsed)))
            case .finishing: Text("正在结束录制…")
            case .chooseFormat:
                Text("导出").foregroundStyle(.secondary)
                ForEach(RecordingFormat.allCases, id: \.self) { format in
                    Button(format.rawValue.uppercased()) { session.export(format) }
                        .help(format == .gif ? "GIF 不含声音" : "保存到录屏目录")
                }
                Button(action: session.discard) {
                    Image(systemName: "trash").foregroundStyle(Color.red)
                }.buttonStyle(.plain).help("丢弃录屏").accessibilityLabel("丢弃录屏")
            case .exporting(let format):
                ProgressView().controlSize(.small)
                Text("正在导出 " + format.rawValue.uppercased() + "…")
            case .confirmDiscard:
                Text("丢弃这段录屏？")
                Button("返回", action: session.keep)
                Button("丢弃", role: .destructive, action: session.discard)
            }
        }
        .font(.system(size: 13, weight: .medium))
        .buttonStyle(.bordered)
        .frame(width: 312, height: 48)
        .background(Color(nsColor: NSColor(srgbRed: 0.08, green: 0.09, blue: 0.12, alpha: 1)),
                    in: RoundedRectangle(cornerRadius: 14))
        .environment(\.colorScheme, .dark)
    }
}
