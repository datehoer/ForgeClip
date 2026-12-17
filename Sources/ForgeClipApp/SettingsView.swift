import ForgeClipAppSupport
@preconcurrency import KeyboardShortcuts
import ServiceManagement
import SwiftUI

enum SettingsTab: String, CaseIterable {
    case general = "通用"
    case capture = "截图与贴图"
    case privacy = "隐私与安全"
    case developer = "开发者与 CLI"
    var art: String {
        switch self {
        case .general: "general"
        case .capture: "capture"
        case .privacy: "privacy"
        case .developer: "dev"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsEditorModel
    var databasePath: String
    @State var selectedTab: SettingsTab = .general

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                StudioLights(settings: true).frame(width: 46, height: 22).padding(.bottom, 2)
                Text("ForgeClip 设置").font(.system(size: 14, weight: .semibold)).padding(.leading, 6)
                Text("Local-First v2.0").font(.system(size: 10, design: .monospaced)).foregroundStyle(Studio.muted)
                    .padding(.leading, 6).padding(.bottom, 10)
                ForEach(SettingsTab.allCases, id: \.self) { tab in
                    let current = selectedTab == tab
                    Button {
                        selectedTab = tab
                    } label: {
                        HStack(spacing: 8) {
                            StudioIcon(tab.art + (current ? "Selected" : "Nav"))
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
                    Text("纯本机离线存储").font(.system(size: 11)).foregroundStyle(Studio.secondary)
                    Spacer()
                }.padding(.horizontal, 10).frame(height: 32).studioBox(Studio.surface)
            }.padding(.horizontal, 12).padding(.top, 13).padding(.bottom, 14).frame(width: 192).background(
                Studio.canvas)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                Text(selectedTab.rawValue).font(.system(size: 16, weight: .semibold))
                    .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 16)
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        switch selectedTab {
                        case .general: GeneralSettingsPane(model: model)
                        case .capture: CaptureSettings()
                        case .privacy: PrivacySettingsPane(model: model)
                        case .developer: DeveloperSettingsPane(databasePath: databasePath)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 24).padding(.bottom, 6)
                }.scrollContentBackground(.hidden).background(Studio.window).id(selectedTab)
                Divider()
                Text(model.lastErrorMessage ?? "所有设置更改即时生效，无需手动保存")
                    .font(.system(size: 11)).foregroundStyle(
                        model.lastErrorMessage == nil ? Studio.muted : Studio.danger
                    )
                    .frame(height: 33).padding(.horizontal, 24)
            }
        }.background(Studio.window).font(.system(size: 12)).foregroundStyle(Studio.primary)
            .toggleStyle(StudioSwitch()).buttonStyle(StudioButton()).tint(Studio.accent).ignoresSafeArea()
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
            VStack(alignment: .leading, spacing: 10) { content }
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
                .lineLimit(mono ? 1 : 2).truncationMode(.middle)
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
                .onChange(of: editing) { _, active in if !active { apply() } }
                .onDisappear { if editing { apply() } }
                Text(unit).font(.system(size: 11)).foregroundStyle(Studio.muted)
            }.padding(.horizontal, 10).frame(height: 28).studioBox(Studio.elevated)
        }
    }
}
private struct GeneralSettingsPane: View {
    @ObservedObject var model: SettingsEditorModel
    @AppStorage(MenuBarMode.defaultsKey) private var mode: MenuBarMode = .minimal
    @State private var historyKey = KeyboardShortcuts.Name.showHistoryPanel.shortcut?.description
    @State private var loginMessage = ""
    @State private var loginBusy = false

    var body: some View {
        SettingsCard {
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
            .onAppear { model.launchAtLogin = SMAppService.mainApp.status == .enabled }
            if !loginMessage.isEmpty { Text(loginMessage).foregroundStyle(.secondary) }
        }
        SettingsCard("菜单栏模式") {
            StudioSegments(
                values: MenuBarMode.allCases, selected: $mode, disabled: historyKey == nil ? .hidden : nil
            ) {
                $0 == .minimal ? "极简（默认）" : $0.title
            }
            Text(modeExplanation).foregroundStyle(Studio.secondary)
            if historyKey == nil { Text("请先设置历史快捷键，才能隐藏图标。").foregroundStyle(Studio.amber) }
        }
        SettingsCard("全局快捷键") {
            HStack {
                Text("打开历史面板")
                Spacer()
                CaptureShortcutRecorder(name: .showHistoryPanel) {
                    historyKey = KeyboardShortcuts.Name.showHistoryPanel.shortcut?.description
                }.frame(width: 104, height: 26)
            }
            Text("三种模式共用快捷键。截图和贴图的快捷键可在「截图与贴图」中修改。").font(.system(size: 11)).foregroundStyle(Studio.secondary)
        }
        SettingsCard("历史存储策略") {
            LimitField(title: "最多保留记录", note: "超过上限时清理最旧的未置顶记录", unit: "条", value: $model.maxHistoryCountText) {
                model.save()
            }
            Divider()
            LimitField(title: "单条文本长度上限", note: "超过上限的文本将跳过记录", unit: "字符", value: $model.maxContentLengthText) {
                model.save()
            }
        }
    }
    private var modeExplanation: String {
        switch mode {
        case .minimal: "左键直接截图，右键或按住 Control 点按打开工具菜单。"
        case .standard: "点按图标，打开截图、贴图和最近三条复制记录。"
        case .hidden: "不显示图标。按 \(historyKey ?? "历史快捷键") 打开历史面板，在「设置」里恢复图标。"
        }
    }
}

private struct PrivacySettingsPane: View {
    @ObservedObject var model: SettingsEditorModel
    var body: some View {
        SettingsCard("敏感内容保护") {
            Toggle(isOn: $model.enableSensitiveDetection) {
                SettingLabel(title: "启用敏感内容检测", note: "自动识别 API Token、密码、SSH 私钥等敏感文本")
            }.onChange(of: model.enableSensitiveDetection) { _, _ in model.saveImmediateChanges() }
            Divider()
            Toggle(isOn: $model.recordSensitiveContent) {
                SettingLabel(title: "仍然记录命中的敏感内容", note: "关闭时直接跳过，不写入本地 SQLite 历史库")
            }.onChange(of: model.recordSensitiveContent) { _, _ in model.saveImmediateChanges() }
        }
        SettingsCard("排除的应用 (Bundle ID)") {
            ForEach(model.excludedBundleIDs, id: \.self) { id in
                HStack {
                    SettingLabel(title: appName(id), note: id, mono: true)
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
            }
        }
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
    private let examples = [
        ("最近记录", "forgeclip recent --limit 10 --json"),
        ("全文检索", "forgeclip search \"SQLite\" --json"),
        ("原始输出", "forgeclip get <id> --raw"),
        ("置顶记录", "forgeclip pin <id>"),
        ("取消置顶", "forgeclip unpin <id>"),
        ("删除记录", "forgeclip delete <id>"),
        ("定期清理", "forgeclip clear --older-than 30d"),
    ]
    var body: some View {
        SettingsCard("命令行接口（供 Agent 与终端脚本调用）") {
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
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(value, forType: .string)
        } label: {
            StudioIcon(icon).frame(width: 16, height: 20)
        }.buttonStyle(.plain).help("复制 \(value)").accessibilityLabel("复制 \(value)")
    }
}
