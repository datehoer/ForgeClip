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
    @State private var conflict = false
    var body: some View {
        KeyboardShortcuts.Recorder("", name: name) { value in
            if name == .showHistoryPanel && value == nil {
                UserDefaults.standard.set(true, forKey: "forgeclip.menu.visible")
            }
            guard let value else { return }
            let others = CaptureCommand.allCases.map(\.name) + [.showHistoryPanel]
            if others.contains(where: { $0 != name && $0.shortcut == value }) {
                name.shortcut = nil
                conflict = true
            }
        }
        .alert("与其他 ForgeClip 操作重复，请换一个组合键", isPresented: $conflict) { Button("好") {} }
    }
}

struct CaptureMenuBar: View {
    let model: ForgeClipAppModel
    var body: some View {
        HStack(spacing: 8) {
            Button {
                model.runCaptureAction(.region)
            } label: {
                Label("截图", systemImage: "viewfinder")
            }
            .buttonStyle(.borderedProminent)
            .help("拖动选区，点按窗口，F 全屏，D 上次选区")
            Button("上次区域") { model.runCaptureAction(.previous) }
            Button("贴图") { model.runCaptureAction(.pasteImage) }
                .help("将剪贴板中的图片贴在桌面上")
            Spacer(minLength: 0)
            Menu {
                ForEach(CaptureCommand.allCases, id: \.self) { command in
                    Button(command.rawValue) { model.runCaptureAction(command) }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .accessibilityLabel("更多截图与贴图操作")
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
    }
}

struct CaptureSettings: View {
    @AppStorage("capture.folder") private var folder = ""
    @AppStorage("capture.format") private var format = "png"
    @AppStorage("capture.quality") private var quality = 0.9
    @AppStorage("capture.saveCopies") private var both = false
    @AppStorage("capture.doubleClick") private var doubleClick = "copy"
    @AppStorage("capture.disableRightCancel") private var disableRightCancel = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("截图与贴图").font(.headline)
            Text("点击窗口或拖动框选。F 全屏，D 上次选区，方向键微调，⌥ 调整大小，⇧ 加速。回车复制，⌘S 保存，T 贴图，Esc 取消。").foregroundStyle(.secondary)
            HStack {
                Text("截图目录")
                Text(folder.isEmpty ? "图片 / ForgeClip" : folder).lineLimit(1).truncationMode(.middle)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("选择…") {
                    let panel = NSOpenPanel()
                    panel.canChooseDirectories = true
                    panel.canChooseFiles = false
                    panel.canCreateDirectories = true
                    if panel.runModal() == .OK, let url = panel.url { folder = url.path }
                }
                Button("默认") { folder = "" }
            }
            HStack {
                Picker("保存格式", selection: $format) {
                    Text("PNG").tag("png")
                    Text("JPEG").tag("jpg")
                    Text("TIFF").tag("tiff")
                }.frame(width: 175)
                if format == "jpg" {
                    Slider(value: $quality, in: 0.3...1) { Text("质量") }
                    Text(quality, format: .percent.precision(.fractionLength(0)))
                }
                Spacer()
                Toggle("保存时同时复制", isOn: $both)
            }
            Divider()
            HStack {
                Picker("双击选区", selection: $doubleClick) {
                    Text("复制").tag("copy")
                    Text("保存").tag("save")
                    Text("贴到桌面").tag("pin")
                    Text("无动作").tag("none")
                }.frame(width: 214)
                Spacer()
                Toggle("右键取消截图", isOn: Binding(get: { !disableRightCancel }, set: { disableRightCancel = !$0 }))
            }
            Text("全局快捷键").font(.headline)
            ForEach(CaptureCommand.allCases, id: \.self) { command in
                HStack {
                    Text(command.rawValue)
                    Spacer()
                    CaptureShortcutRecorder(name: command.name).frame(width: 145)
                }
            }
            Divider()
            Text("贴图可拖动、滚轮缩放，按住 ⌥ 滚动调整透明度。右键操作，双击关闭。关闭贴图不会删除历史。").foregroundStyle(.secondary)
            Text("首次截图需要屏幕录制权限。截图只在本机处理，文字敏感检测不会检查图像中的内容。请先遮盖敏感信息，再确认截图。").foregroundStyle(.secondary)
            Button("打开系统屏幕录制设置") {
                if let url = URL(
                    string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
                {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
}
