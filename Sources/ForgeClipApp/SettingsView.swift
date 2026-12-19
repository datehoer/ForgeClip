import ForgeClipAppSupport
@preconcurrency import KeyboardShortcuts
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

enum SettingsTab: String, CaseIterable {
    case general = "通用"
    case menu = "菜单栏"
    case shortcuts = "快捷键"
    case capture = "截图与贴图"
    case recording = "录屏"
    case privacy = "隐私与安全"
    case developer = "开发者与 CLI"

    var hint: String {
        switch self {
        case .general: "更改自动保存。输入数字后按回车或移开焦点确认。"
        case .menu: "更改立即生效，不会重置快捷键。"
        case .shortcuts: "全局快捷键在其他应用中也可以使用。"
        case .capture: "选区内按 R 可切换到录屏，按 Esc 取消。"
        case .recording: "新设置从下一次录屏生效。录屏不会写入剪贴板历史。"
        case .privacy: "排除规则不会遮挡录屏画面，录制前请移走敏感窗口。"
        case .developer: "命令行与应用共用本机历史数据库。"
        }
    }

    var art: String {
        switch self {
        case .general: "gearshape"
        case .menu: "menubar.rectangle"
        case .shortcuts: "keyboard"
        case .capture: "camera.viewfinder"
        case .recording: "video"
        case .privacy: "lock.shield"
        case .developer: "terminal"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsEditorModel
    var databasePath: String
    var runner: ClipboardPollingRunner? = nil
    var changeMonitoring: (Bool) -> Void = { _ in }
    @State var selectedTab: SettingsTab = .general

    private static var versionLabel: String {
        guard let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String else {
            return "本地开发版"
        }
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        return "v" + version + (build.map { "  ·  Build " + $0 } ?? "")
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                StudioLights(settings: true).frame(width: 46, height: 22).padding(.bottom, 2)
                Text("ForgeClip 设置").font(.system(size: 14, weight: .semibold)).padding(.leading, 6)
                Text(Self.versionLabel).font(.system(size: 10, design: .monospaced)).foregroundStyle(Studio.muted)
                    .padding(.leading, 6).padding(.bottom, 10)
                ForEach(SettingsTab.allCases, id: \.self) { tab in
                    let current = selectedTab == tab
                    Button {
                        selectedTab = tab
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: tab.art).font(.system(size: 14, weight: .medium))
                                .frame(width: 19).foregroundStyle(current ? Studio.bright : Studio.secondary)
                            Text(tab.rawValue)
                            Spacer()
                        }.padding(.horizontal, 10).frame(height: 32)
                            .foregroundStyle(current ? Studio.primary : Studio.secondary)
                            .studioBox(
                                current ? Studio.selection : .clear, stroke: current ? Studio.accent : .clear
                            )
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(current ? .isSelected : [])
                }
                Spacer()
                HStack(spacing: 6) {
                    StudioIcon("lock")
                    Text("历史仅存于本机").font(.system(size: 11)).foregroundStyle(Studio.secondary)
                    Spacer()
                }.padding(.horizontal, 10).frame(height: 32).studioBox(Studio.surface)
            }.padding(.horizontal, 12).padding(.top, 13).padding(.bottom, 14).frame(width: 192).background(
                Studio.canvas)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                Text(selectedTab.rawValue).font(.system(size: 16, weight: .semibold))
                    .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 16)
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        switch selectedTab {
                        case .general:
                            GeneralSettingsPane(model: model, runner: runner, changeMonitoring: changeMonitoring)
                        case .menu: MenuSettingsPane()
                        case .shortcuts: ShortcutSettingsPane()
                        case .recording: RecordingSettings()
                        case .capture: CaptureSettings()
                        case .privacy: PrivacySettingsPane(model: model)
                        case .developer: DeveloperSettingsPane(databasePath: databasePath, runner: runner)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 24).padding(.bottom, 6)
                }.scrollContentBackground(.hidden).background(Studio.window).id(selectedTab)
                Divider()
                Text(model.lastErrorMessage ?? selectedTab.hint)
                    .font(.system(size: 11)).foregroundStyle(
                        model.lastErrorMessage == nil ? Studio.muted : Studio.danger
                    )
                    .frame(height: 33).padding(.horizontal, 24)
            }
        }.background(Studio.window).font(.system(size: 12)).foregroundStyle(Studio.primary)
            .toggleStyle(StudioSwitch()).controlSize(.small).buttonStyle(StudioButton()).tint(Studio.accent).ignoresSafeArea()
    }
}

struct SettingsCard<Content: View>: View {
    let title: String
    let content: Content
    init(_ title: String = "", @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !title.isEmpty {
                Text(title).font(.system(size: 11.5, weight: .medium)).foregroundStyle(Studio.secondary)
            }
            VStack(alignment: .leading, spacing: 8) { content }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 15).padding(.vertical, 13)
                .studioBox(Studio.surface, radius: 10)
        }
    }
}
struct SettingLabel: View {
    let title: String
    let note: String
    var mono = false
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).fontWeight(.medium)
            Text(note).font(.system(size: 11, design: mono ? .monospaced : .default)).foregroundStyle(Studio.muted)
                .lineLimit(mono ? 1 : nil).truncationMode(.middle).fixedSize(horizontal: false, vertical: true)
        }
    }
}
private struct LimitField: View {
    let title: String
    let note: String
    let unit: String
    @Binding var value: String
    let apply: () -> Void
    @FocusState private var editing: Bool
    @State private var original: String?
    private func commitEdit() {
        guard let original else { return }
        self.original = nil
        if original != value { apply() }
    }
    var body: some View {
        HStack {
            SettingLabel(title: title, note: note)
            Spacer()
            HStack(spacing: 6) {
                TextField(title, text: $value).textFieldStyle(.plain).focused($editing).multilineTextAlignment(
                    .trailing
                )
                .font(.system(size: 12, design: .monospaced)).frame(
                    width: max(34, CGFloat(min(12, value.count)) * 8)
                )
                .onSubmit { editing = false }
                .onChange(of: editing) { _, active in
                    if active { original = value }
                    else { commitEdit() }
                }
                .onDisappear { commitEdit() }
                Text(unit).font(.system(size: 11)).foregroundStyle(Studio.muted)
            }.padding(.horizontal, 10).frame(height: 28).studioBox(Studio.elevated)
        }
    }
}
private struct GeneralSettingsPane: View {
    @ObservedObject var model: SettingsEditorModel
    let runner: ClipboardPollingRunner?
    let changeMonitoring: (Bool) -> Void
    @AppStorage(AutomaticUpdates.enabledKey) private var automaticUpdates = true
    @State private var loginMessage = ""
    @State private var loginBusy = false

    private func refreshLoginStatus() {
        let status = SMAppService.mainApp.status
        let enabled = status == .enabled
        if model.launchAtLogin != enabled { model.launchAtLogin = enabled }
        loginMessage = status == .requiresApproval ? "请在系统设置的登录项中确认。" : ""
    }

    var body: some View {
        SettingsCard("启动与运行") {
            Toggle(
                "登录时在后台启动",
                isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { value in
                        loginBusy = true
                        Task { @MainActor in
                            defer { loginBusy = false }
                            do {
                                if value {
                                    try SMAppService.mainApp.register()
                                } else {
                                    try await SMAppService.mainApp.unregister()
                                }
                                loginMessage =
                                    SMAppService.mainApp.status == .requiresApproval
                                    ? "请在系统设置的登录项中确认。" : ""
                            } catch { loginMessage = "无法更改登录项，请将应用放入应用程序目录后重试。" }
                            model.launchAtLogin = SMAppService.mainApp.status == .enabled
                            _ = model.saveImmediateChanges()
                        }
                    })
            )
            .frame(minHeight: 26).disabled(loginBusy)
            .onAppear { refreshLoginStatus() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                if !loginBusy { refreshLoginStatus() }
            }
            if !loginMessage.isEmpty { Text(loginMessage).foregroundStyle(.secondary) }
            Divider()
            Toggle("自动检查并安装更新", isOn: $automaticUpdates)
            if let runner {
                Divider()
                MonitoringSetting(runner: runner, change: changeMonitoring)
            }
        }
        SettingsCard("历史面板与菜单栏") {
            Toggle(isOn: model.switchBinding(\.pasteAfterSelection)) {
                SettingLabel(title: "选中后自动粘贴", note: "历史面板按回车或点按菜单中的记录时生效。关闭后仅复制。")
            }
            Divider()
            Toggle(isOn: model.switchBinding(\.showSourceApp)) {
                SettingLabel(title: "显示来源应用", note: "控制列表、详情和菜单提示中的来源名称，不影响排除规则。")
            }
        }
        SettingsCard("历史存储策略") {
            LimitField(title: "未置顶记录上限", note: "下次记录时清理超额内容，置顶记录不受影响", unit: "条", value: $model.maxHistoryCountText) {
                model.save()
            }
            Divider()
            LimitField(title: "单条文本长度上限", note: "超过上限的文本将跳过记录", unit: "字符", value: $model.maxContentLengthText) {
                model.save()
            }
        }
    }
}

private struct MonitoringSetting: View {
    @ObservedObject var runner: ClipboardPollingRunner
    let change: (Bool) -> Void
    var body: some View {
        Toggle(isOn: Binding(get: { runner.status.isRunning }, set: { change($0) })) {
            SettingLabel(title: "监听剪贴板", note: "暂停期间的复制不会补录，重新启动应用后恢复监听。")
        }
    }
}

private extension SettingsEditorModel {
    func switchBinding(_ key: ReferenceWritableKeyPath<SettingsEditorModel, Bool>) -> Binding<Bool> {
        Binding(get: { self[keyPath: key] }, set: { newValue in
            self[keyPath: key] = newValue
            self.saveImmediateChanges()
        })
    }
}

private struct MenuSettingsPane: View {
    @AppStorage(MenuBarMode.defaultsKey) private var mode: MenuBarMode = .minimal
    @AppStorage(StatusIcon.key) private var statusIcon: StatusIcon = .clipboard
    @AppStorage(MenuPrimaryAction.key) private var primary: MenuPrimaryAction = .automatic
    @AppStorage(MenuPreferences.recentKey) private var recentCount = 3
    private var historyKey: String? { KeyboardShortcuts.Name.showHistoryPanel.shortcut?.description }

    var body: some View {
        SettingsCard("菜单栏模式") {
            StudioSegments(values: MenuBarMode.allCases, selected: $mode,
                           disabled: historyKey == nil ? .hidden : nil) { $0.title }
            Text(explanation).foregroundStyle(Studio.secondary).fixedSize(horizontal: false, vertical: true)
            if historyKey == nil {
                Text("请先在「快捷键」设置打开历史面板的组合键，才能隐藏图标。").foregroundStyle(Studio.amber)
            }
        }
        if mode != .hidden {
            SettingsCard("菜单栏图标") {
                HStack(spacing: 8) {
                    ForEach(StatusIcon.allCases, id: \.self) { icon in
                        let current = icon == statusIcon
                        Button { statusIcon = icon } label: {
                            HStack(spacing: 6) {
                                Image(systemName: icon.rawValue).font(.system(size: 14))
                                Text(icon.title)
                            }.frame(maxWidth: .infinity, minHeight: 32)
                                .foregroundStyle(current ? Studio.bright : Studio.secondary)
                                .studioBox(current ? Studio.selection : Studio.control,
                                           stroke: current ? Studio.accent : Studio.border)
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityAddTraits(current ? .isSelected : [])
                    }
                }
                Text("暂停监听时，图标会暂时切换为暂停标记。").font(.system(size: 11)).foregroundStyle(Studio.secondary)
            }
            SettingsCard("点击图标") {
                HStack {
                    Text("左键")
                    Spacer()
                    Picker("左键", selection: $primary) {
                        ForEach(MenuPrimaryAction.allCases, id: \.self) { action in
                            Text(action == .automatic ? (mode == .minimal ? "跟随模式（截图）" : "跟随模式（菜单）") : action.title)
                                .tag(action)
                        }
                    }.labelsHidden().frame(width: 176, alignment: .trailing).buttonStyle(.automatic)
                }
                Divider()
                HStack {
                    Text("右键或按住 Control 点按")
                    Spacer()
                    Text("打开菜单").foregroundStyle(Studio.secondary)
                }
            }
        }
        if mode == .standard {
            SettingsCard("最近复制") {
                HStack {
                    SettingLabel(title: "显示条数", note: "选 0 可隐藏菜单中的剪贴板内容。")
                    Spacer()
                    StudioSegments(values: Array(0...5), selected: $recentCount, height: 28) { String($0) }
                        .frame(width: 195)
                }
            }
        }
    }

    private var explanation: String {
        switch mode {
        case .minimal: "只显示截图、录屏、贴图等工具，菜单不读取最近复制的内容。"
        case .standard: "显示常用工具和最近复制的记录，可直接复制或粘贴。"
        case .hidden: "按 " + (historyKey ?? "历史快捷键") + " 打开历史面板，点齿轮进入设置即可恢复图标。"
        }
    }
}

private struct PrivacySettingsPane: View {
    @ObservedObject var model: SettingsEditorModel
    @State private var names: [String: String] = [:]
    @State private var pickerError: String?
    var body: some View {
        SettingsCard("敏感内容保护") {
            Toggle(isOn: model.switchBinding(\.enableSensitiveDetection)) {
                SettingLabel(title: "启用敏感内容检测", note: "自动识别 API Token、密码、SSH 私钥等敏感文本")
            }
            Divider()
            Toggle(isOn: model.switchBinding(\.recordSensitiveContent)) {
                SettingLabel(title: "仍然记录命中的敏感内容", note: model.enableSensitiveDetection ? "默认跳过命中内容。开启后，敏感文本也会写入本地历史。" : "检测已关闭，敏感文本不会被自动过滤。")
            }.disabled(!model.enableSensitiveDetection)
        }
        SettingsCard("自动粘贴权限") {
            HStack {
                Text("自动粘贴需要在系统中允许辅助功能。").foregroundStyle(Studio.secondary)
                Spacer()
                Button("辅助功能设置…") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        }
        SettingsCard("排除的应用") {
            HStack {
                Text("跳过这些应用的剪贴板内容和相关截图历史。").foregroundStyle(Studio.secondary)
                Spacer()
                Button("选择应用…", action: chooseApp)
            }
            if let pickerError { Text(pickerError).foregroundStyle(Studio.danger) }
            ForEach(model.excludedBundleIDs, id: \.self) { id in
                HStack {
                    SettingLabel(title: names[id] ?? id, note: id, mono: true)
                    Spacer()
                    Button {
                        model.removeExcludedBundleID(id)
                        model.saveImmediateChanges()
                    } label: {
                        StudioIcon("trash").frame(width: 24, height: 26)
                    }
                    .buttonStyle(.plain).help("取消排除 \(id)").accessibilityLabel("取消排除 \(id)")
                }
                if id != model.excludedBundleIDs.last { Divider() }
            }
            HStack {
                TextField("输入 Bundle ID，如 com.example.app", text: $model.newExcludedBundleID)
                    .textFieldStyle(.plain).font(.system(size: 11, design: .monospaced)).padding(.horizontal, 10)
                    .frame(height: 30).studioBox(Studio.elevated)
                    .onSubmit(add)
                Button("添加排除", action: add).buttonStyle(StudioButton(primary: true))
                    .disabled(model.newExcludedBundleID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .task(id: model.excludedBundleIDs) {
            var resolved = names
            for id in model.excludedBundleIDs where resolved[id] == nil {
                if Task.isCancelled { return }
                resolved[id] = appName(id)
            }
            names = resolved
        }
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let id = Bundle(url: url)?.bundleIdentifier else {
            pickerError = "无法读取应用标识符，可在下方手动填写。"
            return
        }
        pickerError = nil
        model.newExcludedBundleID = id
        add()
    }

    private func add() { if model.addExcludedBundleID() { model.saveImmediateChanges() } }
    private func appName(_ id: String) -> String {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
            return url.deletingPathExtension().lastPathComponent
        }
        let known = [
            "com.1password.1password": "1Password", "com.agilebits.onepassword7": "1Password 7",
            "com.bitwarden.desktop": "Bitwarden", "com.apple.loginwindow": "登录窗口",
        ]
        return known[id] ?? id.split(separator: ".").last.map(String.init) ?? id
    }
}
private struct DeveloperSettingsPane: View {
    var databasePath: String
    let runner: ClipboardPollingRunner?
    private let examples = [
        ("最近记录", "forgeclip recent --limit 10 --json"),
        ("全文检索", "forgeclip search \"SQLite\" --json"),
        ("原始输出", "forgeclip get <id> --raw"),
        ("置顶记录", "forgeclip pin <id>"),
        ("取消置顶", "forgeclip unpin <id>"),
        ("删除记录", "forgeclip delete <id>"),
        ("清理旧记录", "forgeclip clear --older-than 30d"),
    ]
    var body: some View {
        SettingsCard("命令行示例") {
            ForEach(examples, id: \.0) { title, command in
                HStack(spacing: 8) {
                    Text(title).foregroundStyle(Studio.secondary).frame(width: 64, alignment: .leading)
                    Text(command).font(.system(size: 11, design: .monospaced)).foregroundStyle(Studio.running)
                        .textSelection(.enabled)
                        .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                        .studioBox(Studio.elevated, radius: 4)
                    copy(command)
                }
                if command != examples.last?.1 { Divider() }
            }
        }
        SettingsCard("本地 SQLite 数据库") {
            HStack {
                Text((databasePath as NSString).abbreviatingWithTildeInPath).font(
                    .system(size: 11, design: .monospaced)
                )
                .lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                Spacer()
                copy(databasePath, icon: "copyAccent")
            }.padding(.horizontal, 10).frame(height: 33).studioBox(Studio.elevated)
        }
    }
    private func copy(_ value: String, icon: String = "copy") -> some View {
        Button {
            let board = NSPasteboard.general
            let revision = board.clearContents()
            if board.setString(value, forType: .string), board.changeCount == revision {
                runner?.acknowledgeWrite(changeCount: revision)
            }
        } label: {
            StudioIcon(icon).frame(width: 16, height: 20)
        }.buttonStyle(.plain).help("复制 \(value)").accessibilityLabel("复制 \(value)")
    }
}
