import AppKit
@preconcurrency import KeyboardShortcuts
import SwiftUI

enum CaptureCommand: String, CaseIterable {
    case region = "区域截图"
    case record = "选区录屏"
    case window = "光标下的窗口"
    case display = "当前屏幕"
    case previous = "上次选区"
    case pasteImage = "剪贴板贴图"
    case visibility = "显示 / 隐藏贴图"
    case close = "关闭全部贴图"

    @MainActor var name: KeyboardShortcuts.Name {
        switch self {
        case .region: .init("captureArea", default: .init(.a, modifiers: [.command, .shift, .option]))
        case .record: .init("recordArea")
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
    @State private var previous: KeyboardShortcuts.Shortcut?
    @State private var conflict = false
    @State private var editing = false
    var body: some View {
        Button {
            previous = name.shortcut
            editing = true
        } label: {
            Text(name.shortcut?.description ?? "设置快捷键")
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
            NotificationCenter.default.post(name: .forgeClipShortcutChanged, object: nil)
        }
        guard let value else { return }
        let others = CaptureCommand.allCases.map(\.name) + [.showHistoryPanel]
        if let existing = others.first(where: { $0 != name && $0.shortcut == value }) {
            name.shortcut = previous
            KeyboardShortcuts.enable(existing)
            conflict = true
        }
    }
}

struct CaptureSettings: View {
    @AppStorage(CaptureSound.screenshotKey) private var shutterSound = true
    @AppStorage(CaptureOutputPipeline.historyKey) private var includeInHistory = true
    @AppStorage("capture.folder") private var folder = ""
    @AppStorage("capture.format") private var format = "png"
    @AppStorage("capture.quality") private var quality = 0.9
    @AppStorage("capture.saveCopies") private var both = false
    @AppStorage("capture.doubleClick") private var doubleClick = "copy"
    @AppStorage("capture.disableRightCancel") private var disableRightCancel = false

    var body: some View {
        SettingsCard("输出与格式") {
            FolderSetting(folder: $folder, fallback: "~/Pictures/ForgeClip")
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
                SettingLabel(title: "保存时同时复制到剪贴板", note: "按 ⌘S 也复制图片。历史仍遵守暂停和排除规则。")
            }
            Divider()
            Toggle("将截图加入历史记录", isOn: $includeInHistory)
            Divider()
            Toggle("截图完成时播放提示音", isOn: $shutterSound)
        }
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
        SettingsCard("屏幕录制权限") {
            HStack {
                Text("截图和录屏共用此权限。")
                Spacer()
                Button("打开系统设置…") { ScreenPermissionGuide.shared.openSettings() }
            }
        }
    }
}

struct ShortcutSettingsPane: View {
    @State private var confirmReset = false
    @State private var revision = 0

    var body: some View {
        SettingsCard("历史") {
            HStack {
                Text("打开历史面板")
                Spacer()
                CaptureShortcutRecorder(name: .showHistoryPanel)
            }
        }.id("history-\(revision)")
        SettingsCard("截图与录屏") {
            shortcuts([.region, .record, .previous, .window, .display])
        }.id("capture-\(revision)")
        SettingsCard("桌面贴图") {
            shortcuts([.pasteImage, .visibility, .close])
        }.id("pins-\(revision)")
        HStack {
            Text("点按组合键可修改或清除，三种菜单模式共用。").foregroundStyle(Studio.secondary)
            Spacer()
            Button("恢复默认…") { confirmReset = true }
                .alert("恢复所有默认快捷键？", isPresented: $confirmReset) {
                    Button("取消", role: .cancel) {}
                    Button("恢复默认") {
                        let names = [KeyboardShortcuts.Name.showHistoryPanel] + CaptureCommand.allCases.map(\.name)
                        KeyboardShortcuts.reset(names)
                        KeyboardShortcuts.enable(names)
                        revision += 1
                        NotificationCenter.default.post(name: .forgeClipShortcutChanged, object: nil)
                    }
                } message: { Text("保留 ⌘⇧V 打开历史、⌘⌥⇧A 区域截图，其余快捷键会清除。") }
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

private struct FolderSetting: View {
    @Binding var folder: String
    let fallback: String
    var body: some View {
        HStack {
            SettingLabel(title: "保存目录", note: folder.isEmpty ? fallback :
                (folder as NSString).abbreviatingWithTildeInPath, mono: true)
                .help(folder.isEmpty ? fallback : folder)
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
    }
}

struct RecordingSettings: View {
    @AppStorage(CaptureSound.recordingKey) private var recordingSound = true
    @AppStorage(RecordingAudio.systemKey) private var systemAudio = false
    @AppStorage(RecordingAudio.microphoneKey) private var microphone = false
    @AppStorage(RecordingPreferences.cursorKey) private var cursor = true
    @AppStorage(RecordingPreferences.fpsKey) private var fps = 30
    @AppStorage(RecordingPreferences.formatKey) private var format = "ask"
    @AppStorage(RecordingPreferences.folderKey) private var folder = ""
    @AppStorage(RecordingPreferences.gifSizeKey) private var gifSize = 960

    var body: some View {
        SettingsCard("保存与导出") {
            FolderSetting(folder: $folder, fallback: "跟随截图保存目录")
            Divider()
            HStack {
                Text("停止录制后")
                Spacer()
                StudioSegments(values: ["ask", "mp4", "mov", "gif"], selected: $format, height: 28) {
                    $0 == "ask" ? "每次询问" : $0.uppercased()
                }.frame(width: 300)
            }
            if format == "gif" {
                Text("GIF 无声。录到声音时会再次询问导出格式，以免丢失音频。").foregroundStyle(Studio.secondary)
            }
        }
        SettingsCard("画面") {
            HStack {
                Text("视频帧率")
                Spacer()
                StudioSegments(values: RecordingPreferences.frameRates, selected: $fps, height: 28) {
                    "\($0) fps"
                }.frame(width: 214)
            }
            Divider()
            HStack {
                Text("GIF 最长边")
                Spacer()
                StudioSegments(values: RecordingPreferences.gifSizes, selected: $gifSize, height: 28) {
                    "\($0) px"
                }.frame(width: 214)
            }
            Divider()
            Toggle("录制鼠标指针", isOn: $cursor)
        }
        SettingsCard("声音") {
            Toggle("默认录制系统声音", isOn: $systemAudio)
            Divider()
            Toggle("默认录制麦克风", isOn: $microphone)
            Divider()
            Toggle("录屏开始和结束提示音", isOn: $recordingSound)
            HStack {
                Text("录制时可以分别开关。系统声音包括选区外应用的声音。").foregroundStyle(Studio.secondary)
                Spacer()
                Button("麦克风权限…") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        }
    }
}
