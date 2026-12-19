import AppKit
import ForgeClipAppSupport
import ForgeClipCore
@preconcurrency import KeyboardShortcuts
import SwiftUI

@MainActor
final class HistoryPanelController: NSObject, NSWindowDelegate {
    private let history: HistoryMenuModel
    private let panelModel: HistoryPanelModel
    private let runner: ClipboardPollingRunner
    private let databasePath: String
    private let captureAction: () -> Void
    private let openSettingsAction: () -> Void
    private var panel: NSPanel?
    private let pinImageAction: (HistoryMenuItem) -> Void

    init(
        history: HistoryMenuModel,
        panelModel: HistoryPanelModel,
        runner: ClipboardPollingRunner,
        databasePath: String,
        openSettingsAction: @escaping () -> Void,
        captureAction: @escaping () -> Void,
        pinImageAction: @escaping (HistoryMenuItem) -> Void
    ) {
        self.history = history
        self.panelModel = panelModel
        self.runner = runner
        self.databasePath = databasePath
        self.openSettingsAction = openSettingsAction
        self.captureAction = captureAction
        self.pinImageAction = pinImageAction
    }

    func toggle() {
        if panelModel.isPresented && panel?.isMiniaturized != true {
            hide()
        } else {
            show()
        }
    }

    func show() {
        let panel = panel ?? makePanel()
        if panel.isMiniaturized { panel.deminiaturize(nil) }
        centerOnCurrentScreen(panel)
        panel.orderFrontRegardless()
        panel.makeKey()
        panelModel.show()
    }

    func hide() {
        panelModel.hide()
        panel?.orderOut(nil)
    }

    func isHistoryPanelWindow(_ candidate: NSWindow) -> Bool {
        panel === candidate
    }

    nonisolated func windowWillClose(_ notification: Notification) {
        Task { @MainActor [weak self] in
            self?.panelModel.hide()
        }
    }

    private func makePanel() -> NSPanel {
        let keys = HistoryKeys()
        let rootView = HistoryPanelRootView(
            keys: keys,
            history: history,
            panelModel: panelModel,
            runner: runner,
            databasePath: databasePath,
            openSettingsAction: openSettingsAction,
            captureAction: captureAction,
            pinImageAction: { [weak self] item in
                self?.hide()
                self?.pinImageAction(item)
            },
            closeAction: { [weak self] in
                self?.hide()
            },
            beforePasteAction: { [weak self] in
                self?.hide()
            }
        )

        let hostingController = NSHostingController(rootView: rootView)
        let panel = HistoryPanelWindow(
            contentRect: NSRect(
                x: 0, y: 0, width: ForgeClipMetrics.panelWidth, height: ForgeClipMetrics.panelHeight),
            styleMask: [
                .titled, .closable, .miniaturizable, .resizable, .fullSizeContentView, .nonactivatingPanel,
            ],
            backing: .buffered,
            defer: false
        )
        panel.title = "ForgeClip 历史记录"
        panel.cancelAction = { [weak self] in
            self?.hide()
        }
        hostingController.sizingOptions = []
        panel.contentViewController = hostingController
        installStudioChrome(
            panel, size: CGSize(width: ForgeClipMetrics.panelWidth, height: ForgeClipMetrics.panelHeight))
        panel.handleKey = { keys.handle?($0) ?? false }
        panel.delegate = self
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false

        self.panel = panel
        return panel
    }

    private func centerOnCurrentScreen(_ panel: NSPanel) {
        let mouseLocation = NSEvent.mouseLocation
        let targetVisibleFrame = HistoryPanelPlacement.visibleFrame(
            containing: mouseLocation,
            screens: NSScreen.screens.map(\.visibleFrame),
            fallback: panel.screen?.visibleFrame ?? NSScreen.main?.visibleFrame
        )

        guard let targetVisibleFrame else {
            panel.center()
            return
        }

        panel.setFrame(
            HistoryPanelPlacement.centeredFrame(
                windowSize: panel.frame.size,
                visibleFrame: targetVisibleFrame
            ),
            display: false
        )
    }
}

private final class HistoryPanelWindow: NSPanel {
    private let escapeKeyCode: UInt16 = 53

    var handleKey: ((NSEvent) -> Bool)?
    var cancelAction: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == escapeKeyCode, attachedSheet == nil,
            (firstResponder as? NSTextInputClient)?.hasMarkedText() != true
        {
            cancelAction?()
            return
        }

        if event.type == .keyDown, attachedSheet == nil, handleKey?(event) == true { return }
        super.sendEvent(event)
    }

    override func cancelOperation(_ sender: Any?) {
        cancelAction?()
    }
}

@MainActor final class HistoryKeys {
    var handle: ((NSEvent) -> Bool)?
}
struct HistoryPanelRootView: View {
    var keys: HistoryKeys? = nil
    @ObservedObject var history: HistoryMenuModel
    @ObservedObject var panelModel: HistoryPanelModel
    var runner: ClipboardPollingRunner
    var databasePath: String
    var openSettingsAction: () -> Void
    var captureAction: () -> Void
    var pinImageAction: (HistoryMenuItem) -> Void
    var closeAction: () -> Void
    var beforePasteAction: () -> Void
    @State private var searchText: String = ""
    @State private var searchTask: Task<Void, Never>?
    @State var filter: HistoryPanelFilter = .all
    @State private var isClearHistoryConfirmationPresented = false
    @State private var itemPendingDeletion: HistoryMenuItem?
    @State private var isDeleteConfirmationPresented = false
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        let visible = filteredItems
        let item = visible.first { $0.id == history.selectedItemID } ?? visible.first
        return VStack(spacing: 0) {
            topBar
            Divider()
            HStack(spacing: 0) {
                list(visible, selected: item?.id)
                Divider()
                Group {
                    if let item { detail(item) } else { Text("选择一条记录查看详情").foregroundStyle(Studio.muted) }
                }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Studio.surface)
            }
            Divider()
            HistoryPanelStatusBar(
                runner: runner, autoPaste: history.pasteAfterSelection, loadedCount: history.items.count, totalCount: history.totalItemCount,
                error: history.lastErrorMessage
            ) {
                isClearHistoryConfirmationPresented = true
            }
        }.font(.system(size: 12)).foregroundStyle(Studio.primary).tint(Studio.accent)
            .background(Studio.window).ignoresSafeArea()
            .onMoveCommand { direction in
                guard direction == .up || direction == .down else { return }
                moveSelection(direction == .up ? -1 : 1)
            }
            .onExitCommand {
                closeAction()
            }
            .onChange(of: focusSearchRequestID) { _, _ in
                focusSearch()
            }
            .onChange(of: searchText) { _, value in
                scheduleSearch(value)
            }

            .onChange(of: filter) { _, _ in
                ensureSelectionIsVisible()
            }
            .onChange(of: history.items.map(\.id)) { _, _ in
                ensureSelectionIsVisible()
            }
            .onAppear {
                var target = self
                target.keys = nil
                keys?.handle = target.handleKey
                if searchText != history.query {
                    searchText = history.query
                }
                focusSearch()
            }
            .onDisappear {
                keys?.handle = nil
                searchTask?.cancel()
            }
            .confirmationDialog(
                "清空全部历史记录？",
                isPresented: $isClearHistoryConfirmationPresented,
                titleVisibility: .visible
            ) {
                Button("清空全部", role: .destructive) {
                    _ = history.clearAllHistory()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("将删除所有记录，包括置顶记录。系统剪贴板中的当前内容不会改变。")
            }
            .confirmationDialog(
                "删除这条记录？",
                isPresented: $isDeleteConfirmationPresented,
                titleVisibility: .visible
            ) {
                Button("删除记录", role: .destructive) {
                    if let itemPendingDeletion {
                        _ = history.delete(id: itemPendingDeletion.id)
                    }
                    itemPendingDeletion = nil
                }
                Button("取消", role: .cancel) {
                    itemPendingDeletion = nil
                }
            } message: {
                Text("这条记录将从本地历史中移除，系统剪贴板中的当前内容不会改变。")
            }
    }

    private var focusSearchRequestID: Int {
        panelModel.searchFocusRequestID
    }

    private var filteredItems: [HistoryMenuItem] {
        filter == .all ? history.items : history.items.filter(filter.matches)
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        if let input = event.window?.firstResponder as? NSTextInputClient, input.hasMarkedText() { return false }
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if modifiers.isEmpty && (event.keyCode == 125 || event.keyCode == 126) {
            moveSelection(event.keyCode == 125 ? 1 : -1)
            return true
        }
        if modifiers == .command, let key = event.charactersIgnoringModifiers, let number = Int(key), number > 0,
            number <= filteredItems.count
        {
            history.select(id: filteredItems[number - 1].id)
            return true
        }
        if modifiers == .command && event.charactersIgnoringModifiers == "f" {
            focusSearch()
            (event.window?.firstResponder as? NSTextView)?.selectAll(nil)
            return true
        }
        let enter = event.keyCode == 36 || event.keyCode == 76
        if enter && history.query != searchText {
            searchTask?.cancel()
            history.updateQuery(searchText)
            ensureSelectionIsVisible()
            return true
        }
        let copying = modifiers == .command && event.charactersIgnoringModifiers == "c"
        let pinning = modifiers == .command && event.charactersIgnoringModifiers == "p"
        guard enter || copying || pinning else { return false }
        let visible = filteredItems
        guard let item = visible.first(where: { $0.id == history.selectedItemID }) ?? visible.first else {
            return false
        }
        if pinning {
            togglePin(item)
            return true
        }
        if enter && (modifiers.isEmpty || modifiers == .command || modifiers == .shift) {
            paste(item, plain: !isImage(item) && !modifiers.isEmpty)
            return true
        }
        if copying {
            if let text = event.window?.firstResponder as? NSTextView, text.selectedRange().length > 0 {
                return false
            }
            copy(item)
            return true
        }
        return false
    }

    private func moveSelection(_ delta: Int) {
        let items = filteredItems
        guard !items.isEmpty else { return }
        let index = items.firstIndex { $0.id == history.selectedItemID } ?? 0
        history.select(id: items[max(0, min(items.count - 1, index + delta))].id)
    }

    private var topBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                StudioLights().frame(width: 42, height: 10)
                HStack(spacing: 8) {
                    StudioIcon("search")
                    TextField(filter == .images ? "搜索图片、尺寸或来源应用…" : "搜索剪贴板历史、代码片段、来源应用…", text: $searchText)
                        .textFieldStyle(.plain).focused($isSearchFocused).font(.system(size: 13))
                    if !searchText.isEmpty {
                        Button("清除") { searchText = "" }.foregroundStyle(Studio.secondary)
                    }
                    Button {
                        focusSearch()
                    } label: {
                        shortcut("⌘F")
                    }.keyboardShortcut("f")
                }.padding(.horizontal, 10).frame(height: 34).studioBox(Studio.surface)
                Button(action: captureAction) {
                    HStack(spacing: 6) {
                        StudioIcon("camera")
                        Text("截图")
                    }
                    .frame(width: 66, height: 34).studioBox()
                }
                Button(action: openSettingsAction) { StudioIcon("gear").frame(width: 34, height: 34).studioBox() }
                    .accessibilityLabel("设置").help("设置").keyboardShortcut(",")
            }
            HStack(spacing: 6) {
                ForEach(HistoryPanelFilter.chipCases) { tab in
                    let current = filter == tab
                    Button {
                        filter = tab
                    } label: {
                        HStack(spacing: 4) {
                            Text(tab.title)
                            Text(String(tab.count(history.counts))).font(.system(size: 10, design: .monospaced))
                        }.foregroundStyle(current ? Studio.bright : Studio.secondary)
                            .padding(.horizontal, 11).frame(height: 26)
                            .studioBox(
                                current ? Studio.selection : Studio.surface,
                                stroke: current ? Studio.accent : Studio.border, radius: 13)
                    }.accessibilityAddTraits(current ? .isSelected : [])
                }
            }
        }.buttonStyle(.plain).padding(.horizontal, 16).frame(height: 92)
    }

    private func shortcut(_ key: String) -> some View {
        Text(key).font(.system(size: 10, design: .monospaced)).foregroundStyle(Studio.secondary)
            .frame(width: 32, height: 20).studioBox(radius: 4)
    }

    private func list(_ items: [HistoryMenuItem], selected: String?) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        VStack(alignment: .leading, spacing: 4) {
                            if index == 0 || (filter == .all && items[index - 1].isPinned != item.isPinned) {
                                let pinned = item.isPinned && (filter == .all || filter == .pinned)
                                Text(pinned ? "已置顶 · PINNED" : filter.heading)
                                    .font(.system(size: 10, weight: .semibold)).foregroundStyle(
                                        pinned ? Studio.amber : Studio.muted
                                    )
                                    .padding(.top, index == 0 ? 0 : 8)
                            }
                            HistoryRow(item: item, selected: item.id == selected, index: index, showSource: history.showSourceApp)
                                .onTapGesture { history.select(id: item.id) }
                                .contextMenu {
                                    if isImage(item) { Button("贴到桌面") { pinImageAction(item) } }
                                    Button("复制") { copy(item) }
                                    Button(item.isPinned ? "取消置顶" : "置顶") { togglePin(item) }
                                    Divider()
                                    Button("删除记录…", role: .destructive) { requestDelete(item) }
                                }
                        }.id(item.id)
                    }
                    if history.canLoadMore && items.count < filter.count(history.counts) {
                        Button("加载更多") { history.loadMore() }.buttonStyle(.plain)
                            .frame(maxWidth: .infinity).padding(8).id(history.items.count)
                            .onAppear { history.loadMore() }
                    } else if items.isEmpty {
                        Text(history.query.isEmpty ? "暂无记录" : "没有匹配的记录").foregroundStyle(Studio.muted)
                            .frame(maxWidth: .infinity).padding(.top, 60)
                    }
                }.padding(10)
            }
            .onChange(of: selected) { _, id in if let id { proxy.scrollTo(id) } }
            .onChange(of: filter) { _, _ in if let id = items.first?.id { proxy.scrollTo(id, anchor: .top) } }
        }.scrollIndicators(.hidden).frame(width: 391)
    }

    private func copy(_ item: HistoryMenuItem) { history.paste(id: item.id, shouldTriggerPaste: false) }
    private func togglePin(_ item: HistoryMenuItem) { history.setPinned(id: item.id, isPinned: !item.isPinned) }
    private func paste(_ item: HistoryMenuItem, plain: Bool = false) {
        beforePasteAction()
        history.paste(id: item.id, mode: plain ? .plainText : .normal)
    }

    private func detail(_ item: HistoryMenuItem) -> some View {
        let kind = RowKind(item)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    StudioIcon(kind.badge)
                    Text(kind.title).font(.system(size: 10)).foregroundStyle(kind.tint)
                }.padding(.horizontal, 8).frame(height: 22).studioBox(
                    kind.tint.opacity(0.12), stroke: kind.tint.opacity(0.35), radius: 4)
                Text(imageSummary(for: item) ?? kind.summary(item.content)).font(
                    .system(size: 11, design: .monospaced)
                ).lineLimit(1).foregroundStyle(Studio.muted)
                Spacer()
                Button {
                    togglePin(item)
                } label: {
                    StudioIcon("pinned").opacity(item.isPinned ? 1 : 0.5).frame(width: 26, height: 26).studioBox()
                }.keyboardShortcut("p").help(item.isPinned ? "取消置顶" : "置顶").accessibilityLabel(
                    item.isPinned ? "取消置顶" : "置顶")
                Button {
                    requestDelete(item)
                } label: {
                    StudioIcon("trash").frame(width: 26, height: 26).studioBox()
                }
                .help("删除记录").accessibilityLabel("删除记录")
            }.buttonStyle(.plain)
            Group {
                if let url = imageURL(for: item) {
                    VStack(spacing: 10) {
                        LocalImagePreview(url: url, pixels: 1200)
                        Text("滚轮缩放贴图 · 按住 ⌥ 滚动调节透明度").font(.system(size: 11)).foregroundStyle(Studio.muted)
                    }.padding(26)
                } else {
                    ClipTextPreview(content: item.content, code: kind.code).id(item.id)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity).studioBox(Studio.elevated, radius: 10)
            HStack(spacing: 14) {
                if history.showSourceApp { Text("来源 \(item.sourceLabel)").truncationMode(.middle) }
                Text("复制 \(item.copyCount) 次").fixedSize()
                Text("粘贴 \(item.pasteCount) 次").fixedSize()
                Text(relativeTime(for: item.lastCopiedAt)).fixedSize()
            }.font(.system(size: 11)).lineLimit(1).foregroundStyle(Studio.muted)
            HStack(spacing: 8) {
                Button("复制  ⌘C") { copy(item) }
                if isImage(item) {
                    Button("贴到桌面  ⌘T") { pinImageAction(item) }.keyboardShortcut("t")
                } else {
                    Button("纯文本粘贴  ⌘↩") { paste(item, plain: true) }.keyboardShortcut(.return, modifiers: .command)
                }
                Spacer()
                Button(history.pasteAfterSelection ? "粘贴到当前应用  ↩" : "复制并关闭  ↩") { paste(item) }.keyboardShortcut(.return, modifiers: []).buttonStyle(
                    StudioButton(primary: true))
            }.buttonStyle(StudioButton())
        }.padding(.horizontal, 16).padding(.vertical, 14)
    }

    private func ensureSelectionIsVisible() {
        guard !filteredItems.isEmpty else {
            return
        }

        if let selectedID = history.selectedItemID,
            filteredItems.contains(where: { $0.id == selectedID })
        {
            return
        }

        history.select(id: filteredItems[0].id)
    }

    private func requestDelete(_ item: HistoryMenuItem) {
        itemPendingDeletion = item
        isDeleteConfirmationPresented = true
    }

    private func focusSearch() {
        DispatchQueue.main.async {
            isSearchFocused = true
        }
    }

    private func scheduleSearch(_ query: String) {
        searchTask?.cancel()
        searchTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            history.updateQuery(query)
        }
    }

    private func relativeTime(for date: Date) -> String {
        RelativeTimeLabel.text(for: date)
    }

    private func isImage(_ item: HistoryMenuItem) -> Bool {
        item.contentTypeLabel.lowercased() == "image"
    }

    private func imageMetadata(for item: HistoryMenuItem) -> ImageClipMetadata? {
        guard isImage(item),
            let metadataJSON = item.metadataJSON
        else {
            return nil
        }

        return try? ImageClipMetadata(jsonString: metadataJSON)
    }

    private func imageURL(for item: HistoryMenuItem) -> URL? {
        guard let metadata = imageMetadata(for: item) else {
            return nil
        }

        return ForgeClipDatabase.assetsDirectory(forDatabasePath: databasePath)
            .appendingPathComponent(metadata.relativePath)
    }

    private func imageSummary(for item: HistoryMenuItem) -> String? {
        guard let metadata = imageMetadata(for: item) else {
            return nil
        }

        var parts: [String] = [metadata.pasteboardType]
        if let dimensions = metadata.dimensionsLabel {
            parts.append(dimensions)
        }
        parts.append(formattedByteCount(metadata.byteCount))
        return parts.joined(separator: " · ")
    }

    private func formattedByteCount(_ byteCount: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(byteCount), countStyle: .file)
    }

}

private struct HistoryPanelStatusBar: View {
    @ObservedObject var runner: ClipboardPollingRunner
    var autoPaste: Bool
    var loadedCount: Int
    var totalCount: Int
    var error: String?
    var clearAction: () -> Void
    var body: some View {
        let running = runner.status.isRunning
        let color = running ? Studio.running : Studio.amber
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                if running { StudioIcon("running") }
                Text(running ? "监听中 · 本机" : "监听已暂停")
            }.foregroundStyle(color).padding(.horizontal, 9).frame(height: 24)
                .studioBox(color.opacity(0.1), stroke: color.opacity(0.3), radius: 12)
            Text(error ?? "已加载 \(loadedCount) / \(totalCount) 条").foregroundStyle(
                error == nil ? Studio.muted : Studio.danger
            ).lineLimit(1)
            Spacer()
            Text("↑ ↓ 选择   ↩ \(autoPaste ? "粘贴" : "复制")   ⌘P 置顶   Esc 关闭   ·")
            Button("清空历史…", action: clearAction).buttonStyle(.plain).foregroundStyle(Studio.danger).disabled(
                totalCount == 0)
        }.font(.system(size: 11)).foregroundStyle(Studio.muted).frame(height: 34).padding(.horizontal, 14)
    }
}

private struct RowKind {
    var icon: String
    var title: String
    var tint: Color
    var code: Bool
    var badge: String { icon == "image" || icon == "code" ? icon + "Badge" : icon }
    init(_ item: HistoryMenuItem) {
        code = HistoryPanelFilter.code.matches(item)
        switch item.contentTypeLabel {
        case "code": (icon, title, tint) = ("code", "代码", Studio.blue)
        case "image": (icon, title, tint) = ("image", "图片", Studio.pink)
        case "json": (icon, title, tint) = ("json", "JSON", Studio.amber)
        case "shell": (icon, title, tint) = ("shell", "命令", Studio.running)
        case "log": (icon, title, tint) = ("shell", "日志", Studio.running)
        case "prompt": (icon, title, tint) = ("prompt", "提示词", Studio.violet)
        case "url": (icon, title, tint) = ("link", "链接", Studio.amber)
        default: (icon, title, tint) = ("textTool", "文本", Studio.secondary)
        }
    }
    func summary(_ text: String) -> String {
        let swift = icon == "code" && text.prefix(1024).contains("func ")
        let prefix = code ? (swift ? "SWIFT" : icon.uppercased()) + " · " : ""
        return
            "\(prefix)\(text.split(omittingEmptySubsequences:false,whereSeparator:\.isNewline).count) 行 · \(text.count) 字符"
    }
}

private struct HistoryRow: View {
    var item: HistoryMenuItem
    var selected: Bool
    var index: Int
    var showSource: Bool
    @State private var hovered = false
    var body: some View {
        let kind = RowKind(item)
        HStack(spacing: 9) {
            Capsule().fill(selected ? Studio.accent : item.isPinned ? Studio.amber : .clear).frame(
                width: 2, height: 28)
            StudioIcon(kind.icon).frame(width: 30, height: 30).studioBox(
                kind.tint.opacity(0.14), stroke: kind.icon == "image" ? kind.tint.opacity(0.5) : .clear)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.preview).font(.system(size: 12, design: kind.code ? .monospaced : .default)).lineLimit(1)
                HStack(spacing: 5) {
                    if showSource { Text(item.sourceLabel + "  ·").foregroundStyle(Studio.secondary) }
                    Text(RelativeTimeLabel.text(for: item.lastCopiedAt)).foregroundStyle(Studio.muted)
                    if item.copyCount > 1 { Text("×\(item.copyCount)").foregroundStyle(Studio.bright) }
                }.font(.system(size: 11)).lineLimit(1)
            }.frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 4) {
                if item.isPinned { StudioIcon("pinSmall") }
                if index < 9 {
                    Text("⌘\(index+1)").font(.system(size: 10, design: .monospaced)).foregroundStyle(
                        Studio.secondary
                    )
                    .frame(width: 30, height: 20).studioBox(radius: 4)
                }
            }.fixedSize()
        }.padding(.horizontal, 11).frame(height: 52)
            .studioBox(
                selected ? Studio.selection : hovered ? Studio.hover : .clear,
                stroke: selected ? Studio.accent : .clear
            )
            .contentShape(Rectangle()).onHover { hovered = $0 }
            .accessibilityElement(children: .combine).accessibilityAddTraits(
                selected ? [.isSelected, .isButton] : .isButton)
    }
}

private struct ClipTextPreview: View {
    var content: String
    var code: Bool
    @State private var highlighted: AttributedString?
    private static let syntax = try? NSRegularExpression(
        pattern:
            #"//[^\r\n]*|"(?:[^"\\\r\n]|\\.)*"|\b(?:let|var|func|class|struct|import|public|private|return|if|else|try|throws|true|false|nil|def|const|function|async|await|[0-9]+)\b"#
    )
    var body: some View {
        if code {
            ScrollView([.horizontal, .vertical]) {
                HStack(alignment: .top, spacing: 16) {
                    Text(lineNumbers).foregroundStyle(Studio.muted).multilineTextAlignment(.trailing)
                    Text(highlighted ?? AttributedString(content)).textSelection(.enabled)
                }.lineSpacing(5).font(.system(size: 12, design: .monospaced)).padding(.horizontal, 14).padding(
                    .vertical, 10
                ).frame(minWidth: 450, alignment: .leading)
            }.scrollIndicators(.hidden).task(id: content) {
                guard content.utf8.count <= 32000, let syntax = Self.syntax else { return }
                let string = NSMutableAttributedString(string: content)
                for match in syntax.matches(in: content, range: NSRange(location: 0, length: string.length)).prefix(
                    1600)
                {
                    let word = (content as NSString).substring(with: match.range)
                    let color =
                        word.hasPrefix("//")
                        ? Studio.muted
                        : word.hasPrefix("\"") ? Studio.running : word == "return" ? Studio.violet : Studio.bright
                    string.addAttribute(.foregroundColor, value: NSColor(color), range: match.range)
                }
                highlighted = AttributedString(string)
            }
        } else {
            ScrollView {
                Text(content).textSelection(.enabled).font(.system(size: 13)).lineSpacing(5).frame(
                    maxWidth: .infinity, alignment: .leading
                ).padding(14)
            }
        }
    }
    private var lineNumbers: String {
        let count = content.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).count
        return (1...max(1, count)).map { String(format: "%02d", $0) }.joined(separator: "\n")
    }
}

private struct LocalImagePreview: View {
    var url: URL
    var cornerRadius: CGFloat = 8
    var pixels: Int = 112
    @State private var loaded: (String, NSImage)?
    private var cacheKey: String { "\(pixels):\(url.path)" }

    var body: some View {
        Group {
            if let (key, image) = loaded, key == cacheKey {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Image(systemName: "photo")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Studio.pink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Studio.elevated.opacity(0.82), in: RoundedRectangle(cornerRadius: cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(Studio.border.opacity(0.24), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .task(id: cacheKey) {
            let key = cacheKey
            loaded = nil
            if let image = await ClipPreviewImageCache.image(for: url, key: key, pixels: pixels), !Task.isCancelled
            {
                loaded = (key, image)
            }
        }
    }
}

private actor PreviewDecoder {
    static let shared = PreviewDecoder()
    func read(_ url: URL, pixels: Int) -> CGImage? {
        guard !Task.isCancelled else { return nil }
        return CaptureCodec.load(url, thumbnail: pixels)
    }
}

@MainActor
private enum ClipPreviewImageCache {
    private static let images: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 160
        cache.totalCostLimit = 32 * 1024 * 1024
        return cache
    }()

    static func image(for url: URL, key: String, pixels: Int) async -> NSImage? {
        if let cached = images.object(forKey: key as NSString) { return cached }
        guard let bitmap = await PreviewDecoder.shared.read(url, pixels: pixels), !Task.isCancelled else {
            return nil
        }
        let image = NSImage(cgImage: bitmap, size: .zero)
        images.setObject(image, forKey: key as NSString, cost: bitmap.bytesPerRow * bitmap.height)
        return image
    }
}

enum HistoryPanelFilter: String, CaseIterable, Identifiable {
    case all
    case pinned
    case code
    case links
    case images
    case text

    var id: String { rawValue }

    static let chipCases: [HistoryPanelFilter] = [.all, .pinned, .code, .images, .links, .text]

    var title: String {
        switch self {
        case .all:
            return "全部"
        case .pinned:
            return "置顶"
        case .code:
            return "代码"
        case .links:
            return "链接"
        case .images:
            return "图片"
        case .text:
            return "文本"
        }
    }

    var heading: String {
        switch self {
        case .all: "最近复制 · RECENT"
        case .pinned: "已置顶 · PINNED"
        case .images: "图片与截图 · IMAGES"
        case .code: "代码 · CODE"
        case .text: "文本 · TEXT"
        case .links: "链接 · LINKS"
        }
    }

    func count(_ counts: ClipCounts) -> Int {
        switch self {
        case .all: counts.total
        case .pinned: counts.pinned
        case .images: counts.byType[.image, default: 0]
        case .links: counts.byType[.url, default: 0]
        case .text: counts.byType[.text, default: 0] + counts.byType[.prompt, default: 0]
        case .code: [ClipContentType.code, .shell, .json, .log].reduce(0) { $0 + counts.byType[$1, default: 0] }
        }
    }
    func matches(_ item: HistoryMenuItem) -> Bool {
        switch self {
        case .all:
            return true
        case .pinned:
            return item.isPinned
        case .code:
            return ["code", "shell", "json", "log"].contains(item.contentTypeLabel.lowercased())
        case .links:
            return item.contentTypeLabel.lowercased() == "url"
        case .images:
            return item.contentTypeLabel.lowercased() == "image"
        case .text:
            return ["text", "prompt"].contains(item.contentTypeLabel.lowercased())
        }
    }
}
