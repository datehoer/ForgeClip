import ForgeClipAppSupport
import ServiceManagement
@preconcurrency import KeyboardShortcuts
import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: SettingsEditorModel
    var databasePath: String
    @State private var selectedTab: SettingsTab = .general

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            ScrollView {
                Group {
                    switch selectedTab {
                    case .general:
                        GeneralSettingsPane(model: model)
                    case .capture:
                        CaptureSettings()
                    case .privacy:
                        PrivacySettingsPane(model: model)
                    case .developer:
                        DeveloperSettingsPane(databasePath: databasePath)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity)
            }

            SettingsActionBar(model: model)
        }
        .frame(width: ForgeClipMetrics.settingsWidth, height: 520)
        .background(ForgeClipStyle.window)
        .tint(ForgeClipStyle.primary)
    }

    private var header: some View {
        HStack(spacing: 20) {
            Text("ForgeClip")
                .font(.system(size: 17, weight: .semibold))

            Spacer()

            Picker("设置分类", selection: $selectedTab) {
                ForEach(SettingsTab.allCases) { tab in
                    Label(tab.title, systemImage: tab.systemImage)
                        .tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 425)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 20)
        .background(ForgeClipStyle.window)
    }
}

private enum SettingsTab: CaseIterable, Identifiable {
    case general
    case capture
    case privacy
    case developer

    var id: Self { self }

    var title: String {
        switch self {
        case .capture: return "截图"
        case .general:
            return "通用"
        case .privacy:
            return "隐私"
        case .developer:
            return "开发者"
        }
    }

    var systemImage: String {
        switch self {
        case .capture: return "camera.viewfinder"
        case .general:
            return "gearshape"
        case .privacy:
            return "lock.shield"
        case .developer:
            return "terminal"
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
        VStack(alignment: .leading, spacing: 20) {
            SettingsSection(title: "启动与显示") {
                Toggle("登录时在后台启动", isOn: Binding(get: { model.launchAtLogin }, set: { value in
                    loginBusy = true
                    Task { @MainActor in
                        defer { loginBusy = false }
                        do {
                            if value { try SMAppService.mainApp.register() }
                            else { try await SMAppService.mainApp.unregister() }
                            loginMessage = SMAppService.mainApp.status == .requiresApproval
                                ? "请在系统设置的登录项中确认。" : ""
                        } catch { loginMessage = "无法更改登录项，请将应用放入应用程序目录后重试。" }
                        model.launchAtLogin = SMAppService.mainApp.status == .enabled
                        _ = model.saveImmediateChanges()
                    }
                }))
                .disabled(loginBusy)
                .onAppear { model.launchAtLogin = SMAppService.mainApp.status == .enabled }
                if !loginMessage.isEmpty { Text(loginMessage).foregroundStyle(.secondary) }
            }
            SettingsSection(title: "菜单栏模式") {
                Picker("菜单栏模式", selection: $mode) {
                    ForEach(MenuBarMode.allCases) { choice in
                        Text(choice == .minimal ? "极简（默认）" : choice.title)
                            .tag(choice)
                            .disabled(choice == .hidden && historyKey == nil)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                Text(modeExplanation)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                if historyKey == nil {
                    Text("请先设置打开历史面板的快捷键，才能隐藏图标。")
                        .font(.caption).foregroundStyle(ForgeClipStyle.warning)
                }
            }
            SettingsSection(title: "全局快捷键") {
                SettingsShortcutRow {
                    historyKey = KeyboardShortcuts.Name.showHistoryPanel.shortcut?.description
                }
                Text("三种模式共用快捷键。截图和贴图的快捷键可在「截图」中修改。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            SettingsSection(title: "历史记录") {
                SettingsInputRow(
                    title: "最多保留记录",
                    subtitle: "超过上限时，从最旧的未置顶记录开始清理。",
                    value: $model.maxHistoryCountText,
                    suffix: "条",
                    onCommit: { _ = model.save() }
                )

                SettingsInputRow(
                    title: "单条文本长度上限",
                    subtitle: "超过上限的文本不会进入历史记录。",
                    value: $model.maxContentLengthText,
                    suffix: "字符",
                    onCommit: { _ = model.save() }
                )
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
        VStack(alignment: .leading, spacing: 20) {
            SettingsSection(title: "敏感内容") {
                SettingsToggleRow(
                    title: "启用敏感内容检测",
                    subtitle: "识别类似令牌、密码和私钥的文本。",
                    value: $model.enableSensitiveDetection,
                    onChange: { _ = model.saveImmediateChanges() }
                )

                SettingsToggleRow(
                    title: "仍然记录敏感内容",
                    subtitle: "开启后，命中的内容也会保存在本地历史记录中。",
                    value: $model.recordSensitiveContent,
                    onChange: { _ = model.saveImmediateChanges() }
                )
            }

            SettingsSection(title: "排除的应用") {
                VStack(alignment: .leading, spacing: 12) {
                    if model.excludedBundleIDs.isEmpty {
                        Text("暂无排除的应用")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 80, alignment: .center)
                            .background(ForgeClipStyle.surfaceHigh.opacity(0.58), in: RoundedRectangle(cornerRadius: 10))
                    } else {
                        VStack(spacing: 6) {
                            ForEach(model.excludedBundleIDs, id: \.self) { bundleID in
                                HStack(spacing: 10) {
                                    Image(systemName: "app.dashed")
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(.secondary)

                                    Text(bundleID)
                                        .font(.system(size: 12, design: .monospaced))
                                        .lineLimit(1)
                                        .truncationMode(.middle)

                                    Spacer()

                                    ForgeIconButton(title: "移除", systemImage: "trash", tint: ForgeClipStyle.danger) {
                                        model.removeExcludedBundleID(bundleID)
                                        _ = model.saveImmediateChanges()
                                    }
                                }
                                .padding(.horizontal, 12)
                                .frame(height: 38)
                                .background(ForgeClipStyle.surfaceHigh.opacity(0.58), in: RoundedRectangle(cornerRadius: 9))
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        TextField("输入 Bundle ID", text: $model.newExcludedBundleID)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13, design: .monospaced))
                            .padding(.horizontal, 10)
                            .frame(height: 34)
                            .background(ForgeClipStyle.surface, in: RoundedRectangle(cornerRadius: 6))
                            .overlay {
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(ForgeClipStyle.borderControl, lineWidth: 1)
                            }

                        Button {
                            if model.addExcludedBundleID() {
                                _ = model.saveImmediateChanges()
                            }
                        } label: {
                            Label("添加", systemImage: "plus")
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }
}

private struct DeveloperSettingsPane: View {
    var databasePath: String

    private let commands: [(String, String)] = [
        ("最近记录", "forgeclip recent --limit 10 --json"),
        ("搜索记录", "forgeclip search <关键词> --json"),
        ("读取记录", "forgeclip get <记录 ID> --json"),
        ("置顶 / 取消置顶", "forgeclip pin <记录 ID> / forgeclip unpin <记录 ID>"),
        ("删除记录", "forgeclip delete <记录 ID>"),
        ("清理旧记录", "forgeclip clear --older-than 30d")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            SettingsSection(title: "命令行工具") {
                Text("CLI 与 ForgeClip App 使用同一份本地历史记录。记录 ID 可从 recent 或 search 的 JSON 结果中获取。")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                ForEach(commands, id: \.0) { command in
                    HStack(alignment: .firstTextBaseline, spacing: 18) {
                        Text(command.0)
                            .font(.system(size: 13))
                            .frame(width: 104, alignment: .leading)
                        Text(command.1)
                            .font(.system(size: 12, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }

            SettingsSection(title: "本地数据") {
                SettingsRowText(title: "数据库位置", subtitle: "剪贴板内容仅保存在本机。")
                Text(databasePath.isEmpty ? "尚未确定" : databasePath)
                    .font(.system(size: 12, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(ForgeClipStyle.surfaceLow, in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }
}

private struct SettingsSection<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 12) {
                content
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ForgeClipStyle.surfaceRaised, in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(ForgeClipStyle.outline, lineWidth: 1)
            }
        }
    }
}

private struct SettingsInputRow: View {
    var title: String
    var subtitle: String
    @Binding var value: String
    var suffix: String
    var onCommit: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 24) {
            SettingsRowText(title: title, subtitle: subtitle)

            HStack(spacing: 8) {
                TextField(title, text: $value)
                    .textFieldStyle(.plain)
                    .focused($isFocused)
                    .onSubmit(onCommit)
                    .onChange(of: isFocused) { wasFocused, focused in
                        if wasFocused && !focused { onCommit() }
                    }
                    .multilineTextAlignment(.trailing)
                    .font(.system(size: 13, design: .monospaced))
                    .frame(width: 72)

                Text(suffix)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(ForgeClipStyle.surface, in: RoundedRectangle(cornerRadius: 6))
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(ForgeClipStyle.borderControl, lineWidth: 1)
            }
        }
    }
}

private struct SettingsShortcutRow: View {
    let changed: () -> Void
    var body: some View {
        HStack(alignment: .center, spacing: 24) {
            SettingsRowText(
                title: "打开历史面板",
                subtitle: "在其他应用中也可以使用此快捷键。"
            )

            CaptureShortcutRecorder(name: .showHistoryPanel, onShortcutChange: changed)
                .frame(width: 132)
        }
    }
}

private struct SettingsToggleRow: View {
    var title: String
    var subtitle: String
    @Binding var value: Bool
    var onChange: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 24) {
            SettingsRowText(title: title, subtitle: subtitle)

            Toggle(title, isOn: $value)
                .labelsHidden()
                .toggleStyle(.switch)
                .onChange(of: value) { _, _ in onChange() }
        }
    }
}

private struct SettingsRowText: View {
    var title: String
    var subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 13))
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SettingsActionBar: View {
    @ObservedObject var model: SettingsEditorModel

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if let error = model.lastErrorMessage {
                    Text(error)
                        .foregroundStyle(ForgeClipStyle.danger)
                } else if let saved = model.lastSavedMessage {
                    Text(saved)
                        .foregroundStyle(.secondary)
                }
            }
            .font(.caption)
            .lineLimit(1)
            .truncationMode(.tail)

            Spacer()

            Text("设置更改后自动应用")
                .font(.system(size: 11))
                .foregroundStyle(ForgeClipStyle.inkSecondary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(ForgeClipStyle.window)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(ForgeClipStyle.outline.opacity(0.34))
                .frame(height: 1)
        }
    }
}
