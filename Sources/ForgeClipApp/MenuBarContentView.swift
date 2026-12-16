import ForgeClipAppSupport
@preconcurrency import KeyboardShortcuts
import SwiftUI

struct MenuBarContentView: View {
    let model: ForgeClipAppModel
    let mode: MenuBarMode

    var body: some View {
        if let runner = model.runner, let history = model.historyMenuModel {
            QuickMenu(model: model, mode: mode, runner: runner, history: history)
                .frame(width: ForgeClipMetrics.menuWidth)
                .background(Color(nsColor: .windowBackgroundColor))
                .onExitCommand { model.dismissMenu?() }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Text("ForgeClip").font(.headline)
                Text(model.startupError ?? "监听暂不可用").font(.callout)
                Button("退出 ForgeClip", action: model.quit)
            }.padding()
        }
    }
}

private struct QuickMenu: View {
    let model: ForgeClipAppModel
    let mode: MenuBarMode
    @ObservedObject var runner: ClipboardPollingRunner
    @ObservedObject var history: HistoryMenuModel
    @Environment(\.colorScheme) private var scheme
    private var accent: Color {
        scheme == .dark ? Color(red: 0.39, green: 0.40, blue: 0.95) : Color(red: 0.31, green: 0.27, blue: 0.90)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "doc.on.clipboard.fill").foregroundStyle(.white)
                    .frame(width: 21, height: 21).background(accent, in: RoundedRectangle(cornerRadius: 6))
                Text("ForgeClip").font(.system(size: 14, weight: .semibold))
                Spacer()
                Button(action: toggleMonitoring) {
                    HStack(spacing: 5) {
                        Circle().frame(width: 6, height: 6)
                        Text(runner.status.isRunning ? "监听中" : "已暂停")
                    }.font(.system(size: 11, weight: .medium)).padding(.horizontal, 9).frame(height: 22)
                        .foregroundStyle(runner.status.isRunning ? ForgeClipStyle.success : ForgeClipStyle.warning)
                        .background(.quaternary, in: Capsule())
                }
                .buttonStyle(.plain)
                .help(runner.status.isRunning ? "暂停监听" : "恢复监听")
                Menu {
                    ForEach(CaptureCommand.allCases, id: \.self) { command in
                        Button(command.rawValue) { model.runCaptureAction(command) }
                    }
                    Divider()
                    Button(runner.status.isRunning ? "暂停监听" : "恢复监听", action: toggleMonitoring)
                    Button("设置…", action: model.showSettings)
                    Button("退出 ForgeClip", action: model.quit)
                } label: {
                    Image(systemName: "ellipsis").frame(width: 24, height: 24)
                }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .accessibilityLabel("更多操作")
            }.padding(.horizontal, 6).frame(height: 34)
            if mode == .minimal {
                VStack(spacing: 0) {
                    menuRow("区域截图", "viewfinder", CaptureCommand.region.name, primary: true) {
                        model.runCaptureAction(.region)
                    }
                    menuRow("上次选区", "clock.arrow.circlepath", CaptureCommand.previous.name) {
                        model.runCaptureAction(.previous)
                    }
                    menuRow("剪贴板贴图", "pin", CaptureCommand.pasteImage.name) {
                        model.runCaptureAction(.pasteImage)
                    }
                    menuRow("历史中心", "magnifyingglass", .showHistoryPanel, action: model.toggleHistoryPanel)
                    Divider().padding(.vertical, 5)
                    menuRow("设置…", "gearshape", action: model.showSettings)
                    menuRow("退出 ForgeClip", "power", action: model.quit)
                }.padding(.top, 4)
            } else {
                standardActions.padding(.top, 8)
                Text("最近复制").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 7).padding(.top, 13)
                VStack(spacing: 0) {
                    if history.quickItems.isEmpty {
                        Text(history.quickLoadFailed ? "暂时无法读取历史" : "还没有复制记录")
                            .font(.callout).foregroundStyle(.secondary)
                    } else {
                        ForEach(history.quickItems) { item in
                            QuickClipRow(item: item) {
                                model.dismissMenu?()
                                _ = history.paste(id: item.id)
                            }
                            .contextMenu {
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
                }.frame(height: 132, alignment: history.quickItems.isEmpty ? .center : .top).padding(.top, 6)
                Spacer(minLength: 0)
                Divider()
                menuRow("搜索全部历史", "magnifyingglass", .showHistoryPanel, action: model.toggleHistoryPanel)
                    .padding(.top, 6)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    private func toggleMonitoring() {
        if runner.status.isRunning { model.stopMonitoring() } else { model.startMonitoring() }
    }

    private var standardActions: some View {
        HStack(spacing: 8) {
            HStack(spacing: 0) {
                Button {
                    model.runCaptureAction(.region)
                } label: {
                    Label("区域截图", systemImage: "viewfinder").frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                }
                Divider().frame(height: 18)
                Menu {
                    ForEach([CaptureCommand.previous, .window, .display], id: \.self) { command in
                        Button(command.rawValue) { model.runCaptureAction(command) }
                    }
                } label: {
                    Image(systemName: "chevron.down").frame(width: 36, height: 36)
                }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("截图范围")
            }.foregroundStyle(.white).background(accent, in: RoundedRectangle(cornerRadius: 8))
            Button {
                model.runCaptureAction(.pasteImage)
            } label: {
                Label("贴图", systemImage: "pin").frame(width: 100, height: 38)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
            }
        }.buttonStyle(.plain).font(.system(size: 13, weight: .medium)).frame(height: 38).padding(.horizontal, 4)
    }

    private func menuRow(
        _ title: String, _ symbol: String, _ shortcut: KeyboardShortcuts.Name? = nil,
        primary: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 18)
                Text(title)
                Spacer()
                if let key = shortcut?.shortcut {
                    Text(key.description).font(.system(size: 12)).opacity(0.8)
                }
            }
            .font(.system(size: 13, weight: .medium)).padding(.horizontal, 10).frame(height: 34)
            .foregroundStyle(primary ? Color.white : Color.primary)
            .background(primary ? accent : .clear, in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }.buttonStyle(QuickHover())
    }
}

private struct QuickHover: ButtonStyle {
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(hovering ? ForgeClipStyle.fillHover : .clear, in: RoundedRectangle(cornerRadius: 7))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .onHover { hovering = $0 }
    }
}

private struct QuickClipRow: View {
    let item: HistoryMenuItem
    let action: () -> Void

    var body: some View {
        let visual = ClipContentTypeVisual.forItem(item)
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: visual.systemImage).foregroundStyle(visual.tint)
                    .frame(width: 28, height: 28).background(
                        visual.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                Text(item.preview).lineLimit(1)
                Spacer(minLength: 0)
                Text(RelativeTimeLabel.text(for: item.lastCopiedAt)).font(.system(size: 11))
                    .foregroundStyle(.secondary).fixedSize()
            }.padding(.horizontal, 6).frame(height: 44).contentShape(Rectangle())
        }.buttonStyle(QuickHover()).help("粘贴 · \(item.sourceLabel)")
    }
}
