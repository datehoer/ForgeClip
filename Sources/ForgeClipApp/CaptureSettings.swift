import AppKit
@preconcurrency import KeyboardShortcuts
import SwiftUI

enum CaptureCommand: String, CaseIterable {
    case region = "区域截图"
    case window = "光标下的窗口"
    case display = "当前屏幕"
    case previous = "上次选区"
    case pasteImage = "剪贴板贴图"
    case visibility = "显示 / 隐藏贴图"
    case close = "关闭全部贴图"

    @MainActor var name: KeyboardShortcuts.Name {
        switch self {
        case .region: .init("captureArea", default: .init(.a, modifiers: [.command, .shift, .option]))
        case .window: .init("captureWindow")
        case .display: .init("captureDisplay")
        case .previous: .init("capturePrevious")
        case .pasteImage: .init("pinClipboardImage")
        case .visibility: .init("toggleDesktopPins")
        case .close: .init("closeDesktopPins")
        }
    }
}

struct CaptureShortcutRecorder: View {
    let name: KeyboardShortcuts.Name
    var onShortcutChange: (() -> Void)? = nil
    @State private var conflict = false
    @State private var editing = false
    var body: some View {
        Button {
            editing = true
        } label: {
            Text(name.shortcut?.description ?? "点击录制")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(name.shortcut == nil ? Studio.muted : Studio.bright)
                .frame(width: 104, height: 26).studioBox()
        }.buttonStyle(.plain).popover(isPresented: $editing, arrowEdge: .bottom) {
            VStack(spacing: 8) {
                Text("录制快捷键").font(.headline)
                KeyboardShortcuts.Recorder("", name: name, onChange: changed)
                Text("点按输入框后按下组合键").font(.caption).foregroundStyle(.secondary)
            }.padding(16)
        }
        .alert("与其他 ForgeClip 操作重复，请换一个组合键", isPresented: $conflict) { Button("好") {} }
    }
    private func changed(_ value: KeyboardShortcuts.Shortcut?) {
        editing = false
        defer {
            if name == .showHistoryPanel {
                _ = MenuBarMode.resolve(in: .standard, hasHistoryShortcut: name.shortcut != nil)
            }
            onShortcutChange?()
            NotificationCenter.default.post(name: .forgeClipShortcutChanged, object: nil)
        }
        guard let value else { return }
        let others = CaptureCommand.allCases.map(\.name) + [.showHistoryPanel]
        if others.contains(where: { $0 != name && $0.shortcut == value }) {
            name.shortcut = nil
            conflict = true
        }
    }
}

struct CaptureSettings: View {
    @AppStorage(CaptureSound.screenshotKey) private var shutterSound = true
    @AppStorage(CaptureSound.recordingKey) private var recordingSound = true
    @AppStorage(RecordingAudio.systemKey) private var systemAudio = false
    @AppStorage(RecordingAudio.microphoneKey) private var microphone = false
    @AppStorage("capture.folder") private var folder = ""
    @AppStorage("capture.format") private var format = "png"
    @AppStorage("capture.quality") private var quality = 0.9
    @AppStorage("capture.saveCopies") private var both = false
    @AppStorage("capture.doubleClick") private var doubleClick = "copy"
    @AppStorage("capture.disableRightCancel") private var disableRightCancel = false

    var body: some View {
        SettingsCard("输出与格式") {
            HStack {
                SettingLabel(
                    title: "默认保存目录",
                    note: folder.isEmpty
                        ? "~/Pictures/ForgeClip" : (folder as NSString).abbreviatingWithTildeInPath, mono: true)
                Spacer()
                if !folder.isEmpty { Button("恢复默认") { folder = "" } }
                Button("选择目录…") {
                    let panel = NSOpenPanel()
                    panel.canChooseDirectories = true
                    panel.canChooseFiles = false
                    panel.canCreateDirectories = true
                    if panel.runModal() == .OK, let url = panel.url { folder = url.path }
                }
            }
            Divider()
            HStack {
                Text("导出图片格式")
                Spacer()
                StudioSegments(values: ["png", "jpg", "tiff"], selected: $format, height: 26) {
                    $0 == "jpg" ? "JPEG" : $0.uppercased()
                }.frame(width: 146)
            }
            if format == "jpg" {
                HStack {
                    Slider(value: $quality, in: 0.3...1) { Text("质量") }
                    Text(quality, format: .percent.precision(.fractionLength(0)))
                }
            }
            Divider()
            Toggle(isOn: $both) {
                SettingLabel(title: "保存时同时复制到剪贴板", note: "按下 ⌘S 导出文件时同时写入系统剪贴板与历史")
            }
        }
        SettingsCard("提示音") {
            Toggle("截图音效", isOn: $shutterSound)
            Divider()
            Toggle("录屏开始和结束提示音", isOn: $recordingSound)
        }
        SettingsCard("选区录屏") {
            Toggle("默认录制系统声音", isOn: $systemAudio)
            Divider()
            Toggle("默认录制麦克风", isOn: $microphone)
            Text("录制中可暂停、继续，也可点扬声器和麦克风分别开关。系统声音包括选区外应用的声音。")
                .foregroundStyle(Studio.secondary)
            Text("MP4 和 MOV 保留所选声音，GIF 无声。录屏保存到截图目录，不进入剪贴板历史。")
                .foregroundStyle(Studio.secondary)
        }
        SettingsCard("全局截图快捷键") {
            shortcuts([.region, .previous, .pasteImage, .visibility])
        }
        SettingsCard("其他快捷键") { shortcuts([.window, .display, .close]) }
        SettingsCard("选区与贴图") {
            HStack {
                Text("双击选区")
                Spacer()
                StudioSegments(values: ["copy", "save", "pin", "none"], selected: $doubleClick, height: 28) {
                    ["copy": "复制", "save": "保存", "pin": "贴到桌面", "none": "无动作"][$0] ?? $0
                }.frame(width: 276)
            }
            Divider()
            Toggle("右键取消截图", isOn: Binding(get: { !disableRightCancel }, set: { disableRightCancel = !$0 }))
            Text("F 全屏，D 恢复选区，方向键微调，⌥ 调整大小，⇧ 加速。回车复制，⌘S 保存，T 贴图，Esc 取消。").foregroundStyle(Studio.secondary)
            Text("拖动贴图可移动，滚轮缩放，按住 ⌥ 滚动调整透明度。双击关闭贴图会保留历史。").foregroundStyle(Studio.secondary)
        }
        SettingsCard("录屏权限") {
            Text("截图只在本机处理。敏感内容检测只检查文本，请在截图中手动遮盖隐私信息。")
            Button("打开屏幕录制设置与拖拽引导") { ScreenPermissionGuide.shared.openSettings() }
        }
    }
    private func shortcuts(_ commands: [CaptureCommand]) -> some View {
        ForEach(commands, id: \.self) { command in
            HStack {
                Text(command == .region ? "区域截图（拖动选区 / 点按窗口）" : command.rawValue)
                Spacer()
                CaptureShortcutRecorder(name: command.name).frame(width: 104, height: 26)
            }
            if command != commands.last { Divider() }
        }
    }
}
