import AppKit
@preconcurrency import KeyboardShortcuts
import ForgeClipAppSupport
import ForgeClipCore
import SwiftUI

@MainActor
final class HistoryPanelController: NSObject, NSWindowDelegate {
    private let history: HistoryMenuModel
    private let panelModel: HistoryPanelModel
    private let runner: ClipboardPollingRunner
    private let databasePath: String
    private let openSettingsAction: () -> Void
    private var panel: NSPanel?
    private let pinImageAction: (HistoryMenuItem) -> Void

    init(
        history: HistoryMenuModel,
        panelModel: HistoryPanelModel,
        runner: ClipboardPollingRunner,
        databasePath: String,
        openSettingsAction: @escaping () -> Void,
        pinImageAction: @escaping (HistoryMenuItem) -> Void
    ) {
        self.history = history
        self.panelModel = panelModel
        self.runner = runner
        self.databasePath = databasePath
        self.openSettingsAction = openSettingsAction
        self.pinImageAction = pinImageAction
    }

    func toggle() {
        if panelModel.isPresented {
            hide()
        } else {
            show()
        }
    }

    func show() {
        let panel = panel ?? makePanel()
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
        let rootView = HistoryPanelRootView(
            history: history,
            panelModel: panelModel,
            runner: runner,
            databasePath: databasePath,
            openSettingsAction: openSettingsAction,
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
            contentRect: NSRect(x: 0, y: 0, width: ForgeClipMetrics.panelWidth, height: ForgeClipMetrics.panelHeight),
            styleMask: [.titled, .closable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "ForgeClip 历史记录"
        panel.cancelAction = { [weak self] in
            self?.hide()
        }
        panel.contentViewController = hostingController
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

    var cancelAction: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == escapeKeyCode {
            cancelAction?()
            return
        }

        super.sendEvent(event)
    }

    override func cancelOperation(_ sender: Any?) {
        cancelAction?()
    }
}

private struct HistoryPanelRootView: View {
    @ObservedObject var history: HistoryMenuModel
    @ObservedObject var panelModel: HistoryPanelModel
    var runner: ClipboardPollingRunner
    var databasePath: String
    var openSettingsAction: () -> Void
    var pinImageAction: (HistoryMenuItem) -> Void
    var closeAction: () -> Void
    var beforePasteAction: () -> Void
    @State private var searchText: String = ""
    @State private var searchTask: Task<Void, Never>?
    @State private var filter: HistoryPanelFilter = .all
    @State private var isClearHistoryConfirmationPresented = false
    @State private var itemPendingDeletion: HistoryMenuItem?
    @State private var isDeleteConfirmationPresented = false
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                sidebar

                VStack(spacing: 0) {
                    topBar
                    listPane
                }
                .frame(maxWidth: .infinity)

                Divider()

                detailPane
                    .frame(width: ForgeClipMetrics.previewWidth)
            }

            statusBar
        }
        .frame(width: ForgeClipMetrics.panelWidth, height: ForgeClipMetrics.panelHeight)
        .background(ForgeClipStyle.surface)
        .tint(ForgeClipStyle.primary)
        .onMoveCommand { direction in
            switch direction {
            case .up:
                history.moveSelection(.previous)
            case .down:
                history.moveSelection(.next)
            default:
                break
            }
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
        .onSubmit {
            searchTask?.cancel()
            history.updateQuery(searchText)
        }
        .onChange(of: filter) { _, _ in
            ensureSelectionIsVisible()
        }
        .onChange(of: history.items) { _, _ in
            ensureSelectionIsVisible()
        }
        .onAppear {
            if searchText != history.query {
                searchText = history.query
            }
            focusSearch()
        }
        .onDisappear { searchTask?.cancel() }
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
        history.items.filter(filter.matches)
    }

    private var selectedItem: HistoryMenuItem? {
        if let selectedID = history.selectedItemID,
           let item = filteredItems.first(where: { $0.id == selectedID }) {
            return item
        }

        return filteredItems.first
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("ForgeClip")
                        .font(.system(size: 15, weight: .semibold))
                    Text("本地剪贴板")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)

            VStack(spacing: 4) {
                ForEach(HistoryPanelFilter.allCases) { item in
                    Button {
                        filter = item
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: item.systemImage)
                                .font(.system(size: 14))
                                .frame(width: 16)
                            Text(item.title)
                                .font(.system(size: 13, weight: filter == item ? .semibold : .regular))
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity, minHeight: HistoryPanelSidebarLayout.filterRowHeight, alignment: .leading)
                        .foregroundStyle(filter == item ? ForgeClipStyle.accentText : ForgeClipStyle.ink)
                        .background(filter == item ? ForgeClipStyle.selection : Color.clear, in: RoundedRectangle(cornerRadius: HistoryPanelSidebarLayout.filterCornerRadius))
                        .contentShape(RoundedRectangle(cornerRadius: HistoryPanelSidebarLayout.filterCornerRadius))
                    }
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, HistoryPanelSidebarLayout.contentHorizontalPadding)
            .padding(.top, 8)

            Spacer()

            VStack(spacing: 6) {
                Button {
                    openSettingsAction()
                } label: {
                    sidebarUtilityRow(title: "设置", systemImage: "gearshape")
                }
                .buttonStyle(.plain)
            }
            .padding(10)
        }
        .frame(width: HistoryPanelSidebarLayout.sidebarWidth)
        .background(ForgeClipStyle.sidebar)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(ForgeClipStyle.outline.opacity(0.32))
                .frame(width: 1)
        }
    }

    private func sidebarUtilityRow(title: String, systemImage: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .medium))
                .frame(width: 18)
            Text(title)
                .font(.system(size: 13))
            Spacer()
        }
        .padding(.horizontal, 12)
        .frame(height: 28)
        .foregroundStyle(.secondary)
        .background(Color.clear, in: RoundedRectangle(cornerRadius: 8))
    }

    private var topBar: some View {
        ForgeSearchField(
            placeholder: "搜索剪贴板历史…",
            text: $searchText,
            isFocused: $isSearchFocused,
            showsShortcutHint: true
        )
        .padding(12)
        .background(ForgeClipStyle.surface)
        .overlay(alignment: .bottom) {
            ForgeClipStyle.outline.frame(height: 1)
        }
    }

    private var listPane: some View {
        ScrollView {
            LazyVStack(spacing: 1) {
                if filteredItems.isEmpty {
                    Text(searchText.isEmpty ? "此分类暂无记录" : "没有匹配的记录")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 280)
                } else {
                    ForEach(filteredItems) { item in
                        PanelClipRow(
                            item: item,
                            isSelected: selectedItem?.id == item.id,
                            imageURL: imageURL(for: item),
                            selectAction: {
                                history.select(id: item.id)
                            },
                            pinAction: {
                                history.setPinned(id: item.id, isPinned: !item.isPinned)
                            },
                            desktopAction: { pinImageAction(item) },
                            copyAction: {
                                history.paste(id: item.id, shouldTriggerPaste: false)
                            },
                            deleteAction: {
                                requestDelete(item)
                            }
                        )
                    }
                }

                if HistoryPanelListFooter.shouldShow(canLoadMore: history.canLoadMore) {
                    PanelLoadMoreFooter(
                        loadedCount: history.items.count,
                        totalCount: history.totalItemCount,
                        action: history.loadMore
                    )
                    .id(history.items.count)
                    .onAppear {
                        history.loadMore()
                    }
                }
            }
            .padding(4)
        }
        .background(ForgeClipStyle.surface)
    }

    @ViewBuilder
    private var detailPane: some View {
        if let item = selectedItem {
            let visual = ClipContentTypeVisual.forItem(item)
            let itemImageURL = imageURL(for: item)

            VStack(spacing: 0) {
                HStack(alignment: .center, spacing: 8) {
                    if let itemImageURL = itemImageURL {
                        LocalImagePreview(url: itemImageURL, cornerRadius: 6)
                            .frame(width: 28, height: 28)
                    } else {
                        Image(systemName: visual.systemImage)
                            .font(.system(size: 16))
                            .foregroundStyle(visual.tint)
                            .frame(width: 28, height: 28)
                            .background(ForgeClipStyle.surface, in: RoundedRectangle(cornerRadius: 6))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.preview.isEmpty ? "（空文本）" : item.preview)
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                        Text(detailSubtitle(for: item))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(ForgeClipStyle.surfaceRaised)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(ForgeClipStyle.outline.opacity(0.30))
                        .frame(height: 1)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(previewTitle(for: item))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .textCase(.uppercase)

                                Spacer()

                                ForgeIconButton(title: item.isPinned ? "取消置顶" : "置顶", systemImage: item.isPinned ? "pin.fill" : "pin", tint: item.isPinned ? ForgeClipStyle.pinned : .secondary) {
                                    history.setPinned(id: item.id, isPinned: !item.isPinned)
                                }

                                if !isImage(item) {
                                    ForgeIconButton(title: "纯文本粘贴", systemImage: "textformat", tint: .secondary) {
                                        beforePasteAction()
                                        history.paste(id: item.id, mode: .plainText)
                                    }
                                    .keyboardShortcut(.return, modifiers: .command)
                                }

                                ForgeIconButton(title: "删除记录", systemImage: "trash", tint: ForgeClipStyle.danger) {
                                    requestDelete(item)
                                }
                            }

                            if let itemImageURL = itemImageURL {
                                LocalImagePreview(url: itemImageURL, cornerRadius: 12, pixels: 1024)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 180)

                                if let imageSummary = imageSummary(for: item) {
                                    Text(imageSummary)
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                        .textSelection(.enabled)
                                }
                            } else {
                                Text(item.content)
                                    .font(previewFont(for: item))
                                    .foregroundStyle(previewForeground(for: item))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(12)
                        .background(previewBackground(for: item), in: RoundedRectangle(cornerRadius: 8))
                        .overlay {
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(ForgeClipStyle.outline.opacity(0.24), lineWidth: 1)
                        }

                        HStack(spacing: 8) {
                            Label("复制 \(item.copyCount) 次", systemImage: "doc.on.doc")
                            Label("粘贴 \(item.pasteCount) 次", systemImage: "arrow.down.doc")
                            Label(item.isPinned ? "已置顶" : "未置顶", systemImage: "pin")
                        }
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    }
                    .padding(16)
                }
                HStack(spacing: 8) {
                    if isImage(item) {
                        Button("贴到桌面") { pinImageAction(item) }
                    }
                    Button("复制") {
                        history.paste(id: item.id, shouldTriggerPaste: false)
                    }
                    Button("粘贴") {
                        beforePasteAction()
                        history.paste(id: item.id, mode: .normal)
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: [])
                    if !isImage(item) {
                        Button("纯文本") {
                            beforePasteAction()
                            history.paste(id: item.id, mode: .plainText)
                        }
                        .keyboardShortcut(.return, modifiers: .command)
                    }
                }
                .font(.system(size: 12))
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(ForgeClipStyle.surfaceRaised)
            }
            .background(ForgeClipStyle.surfaceRaised)
        } else {
            Text("选择一条记录查看详情")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var statusBar: some View {
        HistoryPanelStatusBar(
            runner: runner,
            loadedCount: history.items.count,
            totalCount: history.totalItemCount,
            clearAction: { isClearHistoryConfirmationPresented = true }
        )
    }

    private func ensureSelectionIsVisible() {
        guard !filteredItems.isEmpty else {
            return
        }

        if let selectedID = history.selectedItemID,
           filteredItems.contains(where: { $0.id == selectedID }) {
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

    private func detailSubtitle(for item: HistoryMenuItem) -> String {
        let copied = "\(item.sourceLabel) · 复制于\(relativeTime(for: item.lastCopiedAt))"
        if let imageSummary = imageSummary(for: item) {
            return "\(copied) · \(imageSummary)"
        }
        return "\(copied) · \(item.content.count) 字符"
    }

    private func formattedByteCount(_ byteCount: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(byteCount), countStyle: .file)
    }

    private func previewTitle(for item: HistoryMenuItem) -> String {
        switch item.contentTypeLabel.lowercased() {
        case "image":
            return "图片预览"
        case "code", "shell", "json":
            return "代码预览"
        case "url":
            return "链接预览"
        default:
            return "文本预览"
        }
    }

    private func previewFont(for item: HistoryMenuItem) -> Font {
        switch item.contentTypeLabel.lowercased() {
        case "code", "shell", "json", "log":
            return .system(size: 12, design: .monospaced)
        default:
            return .system(size: 14)
        }
    }

    private func previewForeground(for item: HistoryMenuItem) -> Color {
        switch item.contentTypeLabel.lowercased() {
        case "code", "shell", "json", "log":
            return ForgeClipStyle.ink
        default:
            return ForgeClipStyle.ink
        }
    }

    private func previewBackground(for item: HistoryMenuItem) -> Color {
        switch item.contentTypeLabel.lowercased() {
        case "code", "shell", "json", "log":
            return ForgeClipStyle.surface
        default:
            return ForgeClipStyle.surfaceRaised
        }
    }
}

private struct HistoryPanelStatusBar: View {
    @State private var historyKey = KeyboardShortcuts.Name.showHistoryPanel.shortcut?.description
    @ObservedObject var runner: ClipboardPollingRunner
    var loadedCount: Int
    var totalCount: Int
    var clearAction: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text("已加载 \(loadedCount) / \(totalCount) 条")
            Rectangle()
                .fill(ForgeClipStyle.outline)
                .frame(width: 1, height: 12)
            if let historyKey {
                Label(historyKey, systemImage: "keyboard")
                    .help("显示或隐藏历史面板")
            }

            Button(action: clearAction) {
                Label("清空历史…", systemImage: "trash")
            }
            .buttonStyle(.plain)
            .foregroundStyle(totalCount == 0 ? ForgeClipStyle.inkDisabled : ForgeClipStyle.danger)
            .disabled(totalCount == 0)

            Spacer()

            Circle()
                .fill(runner.status.isRunning ? ForgeClipStyle.success : ForgeClipStyle.warning)
                .frame(width: 7, height: 7)
            Text(runner.status.isRunning ? "正在监听" : "已暂停监听")
        }
        .font(.system(size: 11))
        .foregroundStyle(ForgeClipStyle.inkSecondary)
        .padding(.horizontal, 16)
        .frame(height: 30)
        .onReceive(NotificationCenter.default.publisher(for: .forgeClipShortcutChanged)) { _ in
            historyKey = KeyboardShortcuts.Name.showHistoryPanel.shortcut?.description
        }
        .background(ForgeClipStyle.window)
        .overlay(alignment: .top) {
            ForgeClipStyle.outline.frame(height: 1)
        }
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
            if let (key,image) = loaded, key == cacheKey {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Image(systemName: "photo")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(ForgeClipStyle.kindImage)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(ForgeClipStyle.surfaceHigh.opacity(0.82), in: RoundedRectangle(cornerRadius: cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(ForgeClipStyle.outline.opacity(0.24), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .task(id:cacheKey) {
            let key = cacheKey
            loaded = nil
            if let image = await ClipPreviewImageCache.image(for:url,key:key,pixels:pixels), !Task.isCancelled {
                loaded = (key,image)
            }
        }
    }
}

private actor PreviewDecoder {
    static let shared = PreviewDecoder()
    func read(_ url: URL, pixels: Int) -> CGImage? {
        guard !Task.isCancelled else { return nil }
        return CaptureCodec.load(url,thumbnail:pixels)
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
        guard let bitmap = await PreviewDecoder.shared.read(url,pixels:pixels), !Task.isCancelled else { return nil }
        let image = NSImage(cgImage:bitmap,size:.zero)
        images.setObject(image, forKey:key as NSString,cost:bitmap.bytesPerRow * bitmap.height)
        return image
    }
}

private struct PanelClipRow: View {
    var item: HistoryMenuItem
    var isSelected: Bool
    var imageURL: URL?
    var selectAction: () -> Void
    var pinAction: () -> Void
    var desktopAction: () -> Void
    var copyAction: () -> Void
    var deleteAction: () -> Void
    @State private var isHovering = false
    @Environment(\.controlActiveState) private var controlActiveState

    var body: some View {
        let visual = ClipContentTypeVisual.forItem(item)
        let activeSelection = isSelected && controlActiveState == .active

        HStack(spacing: 12) {
            Group {
                if let imageURL {
                    LocalImagePreview(url: imageURL, cornerRadius: 4)
                } else {
                    Image(systemName: visual.systemImage)
                        .font(.system(size: 16))
                        .foregroundStyle(activeSelection ? ForgeClipStyle.primary : visual.tint)
                }
            }
            .frame(width: 28, height: 28)
            .background(activeSelection ? ForgeClipStyle.onAccent : ForgeClipStyle.surfaceRaised, in: RoundedRectangle(cornerRadius: 6))

            VStack(alignment: .leading, spacing: 2) {
                Text(item.preview.isEmpty ? "（空文本）" : item.preview)
                    .font(.system(size: 13, design: isCodeLike ? .monospaced : .default))
                    .lineLimit(1)
                Text("\(item.sourceLabel) · \(relativeTime(for: item.lastCopiedAt))")
                    .font(.system(size: 12))
                    .lineLimit(1)
                    .foregroundStyle(activeSelection ? ForgeClipStyle.onAccent : ForgeClipStyle.inkSecondary)
            }

            Spacer(minLength: 0)

            VStack(alignment: .trailing, spacing: 2) {
                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 11))
                }
                if item.copyCount > 1 {
                    Text("×\(item.copyCount)")
                        .font(.system(size: 11))
                }
            }
            .foregroundStyle(activeSelection ? ForgeClipStyle.onAccent : ForgeClipStyle.accentText)
        }
        .foregroundStyle(activeSelection ? ForgeClipStyle.onAccent : ForgeClipStyle.ink)
        .padding(.horizontal, 12)
        .frame(height: ForgeClipMetrics.rowHeight)
        .background(rowBackground, in: RoundedRectangle(cornerRadius: 6))
        .contentShape(RoundedRectangle(cornerRadius: 6))
        .onTapGesture(perform: selectAction)
        .onHover { isHovering = $0 }
        .contextMenu {
            if imageURL != nil { Button("贴到桌面", systemImage: "macwindow.on.rectangle", action: desktopAction) }
            Button("复制", systemImage: "doc.on.doc", action: copyAction)
            Button(item.isPinned ? "取消置顶" : "置顶", systemImage: "pin", action: pinAction)
            Divider()
            Button("删除记录…", systemImage: "trash", role: .destructive, action: deleteAction)
        }
    }

    private var isCodeLike: Bool {
        ["code", "shell", "json", "log"].contains(item.contentTypeLabel.lowercased())
    }

    private var rowBackground: Color {
        if isSelected {
            return controlActiveState == .active ? ForgeClipStyle.primary : ForgeClipStyle.selectionInactive
        }
        if item.isPinned { return ForgeClipStyle.selection }
        return isHovering ? ForgeClipStyle.fillHover : .clear
    }

    private func relativeTime(for date: Date) -> String {
        RelativeTimeLabel.text(for: date)
    }
}

private struct PanelLoadMoreFooter: View {
    var loadedCount: Int
    var totalCount: Int
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.down.circle")
                Text("加载更多")
                Text("\(loadedCount) / \(totalCount)")
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 12, weight: .medium))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .foregroundStyle(ForgeClipStyle.primary)
            .background(ForgeClipStyle.surfaceLow.opacity(0.62), in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(ForgeClipStyle.outline.opacity(0.24), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .help("加载更多")
    }
}

private enum HistoryPanelFilter: String, CaseIterable, Identifiable {
    case all
    case pinned
    case code
    case links
    case images
    case text

    var id: String { rawValue }

    static let chipCases: [HistoryPanelFilter] = [.all, .text, .images, .code, .links, .pinned]

    var title: String {
        switch self {
        case .all:
            return "全部记录"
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

    var chipTitle: String {
        switch self {
        case .all:
            return "全部类型"
        case .links:
            return "链接"
        case .images:
            return "图片"
        default:
            return title
        }
    }

    var systemImage: String {
        switch self {
        case .all:
            return "doc.on.clipboard"
        case .pinned:
            return "pin"
        case .code:
            return "terminal"
        case .links:
            return "link"
        case .images:
            return "photo"
        case .text:
            return "text.alignleft"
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
