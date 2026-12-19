import ForgeClipAppSupport
import ForgeClipCore
@preconcurrency import KeyboardShortcuts
import SwiftUI

struct MenuBarContentView: View {
    let model: ForgeClipAppModel
    let mode: MenuBarMode
    var recentCount: Int = 3

    var body: some View {
        let size = MenuLayout.size(for: mode, unavailable: model.runner == nil, recentCount: recentCount)
        Group {
            if let runner = model.runner, let history = model.historyMenuModel {
                QuickMenu(model: model, mode: mode, recentCount: recentCount, runner: runner, history: history)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("ForgeClip").font(.headline)
                    Text(model.startupError ?? "监听暂不可用").font(.callout)
                    Button("退出", action: model.quit)
                }.padding()
            }
        }
        .frame(width: size.width, height: size.height)
        .foregroundStyle(MenuPalette.primary)
        .background(MenuPalette.window)
        .onExitCommand { model.dismissMenu?() }
    }
}

private struct QuickMenu: View {
    let model: ForgeClipAppModel
    let mode: MenuBarMode
    var recentCount: Int = 3
    @ObservedObject var runner: ClipboardPollingRunner
    @ObservedObject var history: HistoryMenuModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.bottom, 4)
            if mode == .minimal {
                row("截图", .capture, CaptureCommand.region.name, primary: true) {
                    model.runCaptureAction(.region)
                }.help("区域截图")
                row("选区录屏", nil, CaptureCommand.record.name) { model.runCaptureAction(.record) }
                row("上次选区", .previous, CaptureCommand.previous.name) {
                    model.runCaptureAction(.previous)
                }
                row("贴图", .pin, CaptureCommand.pasteImage.name) {
                    model.runCaptureAction(.pasteImage)
                }.help("将剪贴板图片贴到桌面")
                row("历史", .history, .showHistoryPanel, action: model.toggleHistoryPanel)
                separator
                row("设置", .settings, action: model.showSettings)
                row("退出", .quit, action: model.quit).help("退出 ForgeClip")
            } else {
                standardActions
                if recentCount > 0 {
                    Text(history.pasteAfterSelection ? "最近复制 · 点按粘贴" : "最近复制 · 点按复制")
                        .font(.system(size: 11, weight: .medium)).foregroundStyle(MenuPalette.secondary)
                        .frame(maxWidth: .infinity, minHeight: 16, alignment: .leading)
                        .padding(.leading, 8).padding(.top, 8).padding(.bottom, 4)
                    recentCopies
                }
                separator
                HStack(spacing: 3) {
                    row("历史", .history, .showHistoryPanel, action: model.toggleHistoryPanel)
                    footerButton("设置", .settings, model.showSettings)
                    footerButton("退出 ForgeClip", .quit, model.quit)
                }
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
    }

    private func footerButton(_ title: String, _ icon: MenuGlyph, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            icon.view.frame(width: 30, height: 28).contentShape(Rectangle())
        }.buttonStyle(QuickHover()).help(title).accessibilityLabel(title)
    }

    private var separator: some View {
        Rectangle().fill(MenuPalette.hover).frame(height: 1).padding(.horizontal, 8).frame(height: 10)
    }

    private var header: some View {
        HStack(spacing: 6) {
            MenuGlyph.brand.view
            Text("ForgeClip").font(.system(size: 13, weight: .semibold))
            Spacer(minLength: 4)
            let running = runner.status.isRunning
            let status = running ? MenuPalette.running : ForgeClipStyle.warning
            Button(action: toggleMonitoring) {
                HStack(spacing: 4) {
                    if running {
                        (scheme == .dark ? MenuGlyph.activeDark : .activeLight).view
                    } else {
                        Image(systemName: "pause.fill").font(.system(size: 8))
                    }
                    Text(running ? "监听中" : "已暂停")
                }
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(status).padding(.horizontal, 7).frame(height: 20)
                .background(status.opacity(0.10), in: Capsule())
                .overlay(Capsule().strokeBorder(status.opacity(0.28)))
                .frame(height: 28).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(running ? "暂停监听" : "恢复监听")
            Menu {
                ForEach([CaptureCommand.window, .display, .visibility, .close], id: \.self) { command in
                    Button(command.rawValue) { model.runCaptureAction(command) }
                }
                Divider()
                Button(running ? "暂停监听" : "恢复监听", action: toggleMonitoring)
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(MenuPalette.secondary).frame(width: 20, height: 26)
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel("更多操作").help("更多操作")
        }
        .padding(.leading, 5).padding(.trailing, 3).frame(height: 30)
    }

    private func toggleMonitoring() {
        if runner.status.isRunning { model.stopMonitoring() } else { model.startMonitoring() }
    }

    private var standardActions: some View {
        HStack(spacing: 6) {
            HStack(spacing: 0) {
                Button {
                    model.runCaptureAction(.region)
                } label: {
                    HStack(spacing: 7) {
                        MenuGlyph.capture.view
                        Text("截图")
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                }.help("区域截图")
                Rectangle().fill(.white.opacity(0.23)).frame(width: 1, height: 15)
                Menu {
                    ForEach([CaptureCommand.previous, .window, .display], id: \.self) { command in
                        Button(command.rawValue) { model.runCaptureAction(command) }
                    }
                } label: {
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                        .frame(width: 28, height: 30)
                }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .environment(\.colorScheme, .dark)
                .accessibilityLabel("截图范围")
            }.foregroundStyle(.white).background(MenuPalette.accent, in: RoundedRectangle(cornerRadius: 7))
            tool("录屏", symbol: "video", command: .record)
            tool("贴图", symbol: "pin", command: .pasteImage)
        }.buttonStyle(.plain).font(.system(size: 12, weight: .medium)).frame(height: 32).padding(.horizontal, 3)
    }

    private func tool(_ title: String, symbol: String, command: CaptureCommand) -> some View {
        Button { model.runCaptureAction(command) } label: {
            Label(title, systemImage: symbol).labelStyle(.titleAndIcon)
                .frame(width: 68, height: 32)
                .background(MenuPalette.control, in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(MenuPalette.border))
                .contentShape(Rectangle())
        }.help(command == .record ? "框选区域后设置录屏" : "将剪贴板图片贴到桌面")
    }

    private var recentCopies: some View {
        VStack(spacing: 0) {
            if history.quickItems.isEmpty {
                Text(history.quickLoadFailed ? "历史读取失败" : "暂无记录")
                    .font(.callout).foregroundStyle(MenuPalette.secondary)
            } else {
                ForEach(history.quickItems) { item in
                    QuickClipRow(item: item, showSource: history.showSourceApp, autoPaste: history.pasteAfterSelection) {
                        model.dismissMenu?()
                        _ = history.paste(id: item.id)
                    }.contextMenu {
                        Button("复制") { _ = history.paste(id: item.id, shouldTriggerPaste: false) }
                        if item.contentTypeLabel.lowercased() == "image" {
                            Button("贴到桌面") { model.pinHistory(item) }
                        } else {
                            Button("纯文本粘贴") {
                                model.dismissMenu?()
                                _ = history.paste(id: item.id, mode: .plainText)
                            }
                        }
                    }
                }
            }
        }.frame(height: CGFloat(recentCount * 34), alignment: history.quickItems.isEmpty ? .center : .top)
    }

    private func row(
        _ title: String, _ glyph: MenuGlyph?, _ shortcut: KeyboardShortcuts.Name? = nil,
        primary: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let glyph { glyph.view.frame(width: 16) }
                else { Image(systemName: "video").frame(width: 16) }
                Text(title).lineLimit(1).fixedSize()
                Spacer(minLength: 4)
                if let key = shortcut?.shortcut {
                    Text(key.description).font(.system(size: 11))
                        .lineLimit(1).minimumScaleFactor(0.85)
                        .foregroundStyle(primary ? .white : MenuPalette.secondary)
                        .padding(.horizontal, 5).frame(height: 18)
                        .background(
                            primary ? Color.white.opacity(0.10) : MenuPalette.control,
                            in: RoundedRectangle(cornerRadius: 4)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4).strokeBorder(
                                primary ? Color.white.opacity(0.22) : MenuPalette.border))
                }
            }
            .font(.system(size: 12, weight: primary ? .medium : .regular)).padding(.horizontal, 8).frame(height: 28)
            .foregroundStyle(primary ? Color.white : mode == .standard ? MenuPalette.bright : MenuPalette.primary)
            .background(primary ? MenuPalette.accent : .clear, in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }.buttonStyle(QuickHover())
    }
}

private struct QuickHover: ButtonStyle {
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(hovering ? MenuPalette.hover : .clear, in: RoundedRectangle(cornerRadius: 7))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .onHover { hovering = $0 }
    }
}

private struct QuickClipRow: View {
    let item: HistoryMenuItem
    let showSource: Bool
    let autoPaste: Bool
    let action: () -> Void

    private var preview: String {
        guard item.contentTypeLabel.lowercased() == "image" else { return item.preview }
        guard let json = item.metadataJSON, let image = try? ImageClipMetadata(jsonString: json),
            let size = image.dimensionsLabel
        else { return "图片" }
        return "图片 · " + size
    }

    @ViewBuilder private var glyph: some View {
        let visual = ClipContentTypeVisual.forItem(item)
        let type = item.contentTypeLabel.lowercased()
        if !item.isPinned, ["code", "shell", "image"].contains(type), let icon = MenuGlyph(rawValue: type) {
            icon.view
        } else {
            Image(systemName: visual.systemImage).foregroundStyle(visual.tint)
        }
    }

    var body: some View {
        let visual = ClipContentTypeVisual.forItem(item)
        Button(action: action) {
            HStack(spacing: 7) {
                glyph.frame(width: 24, height: 24)
                    .background(visual.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                Text(preview).lineLimit(1).truncationMode(.tail)
                    .font(.system(size: 12))
                Spacer(minLength: 0)
                Text(RelativeTimeLabel.text(for: item.lastCopiedAt)).font(.system(size: 10.5))
                    .foregroundStyle(MenuPalette.secondary).fixedSize()
            }.padding(.horizontal, 6).frame(height: 34).contentShape(Rectangle())
        }.buttonStyle(QuickHover()).help((autoPaste ? "粘贴" : "复制") + (showSource ? " · " + item.sourceLabel : ""))
    }
}
