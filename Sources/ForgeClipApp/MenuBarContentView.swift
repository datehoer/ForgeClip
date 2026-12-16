import ForgeClipAppSupport
import ForgeClipCore
import SwiftUI

struct MenuBarContentView: View {
    @ObservedObject var model: ForgeClipAppModel

    var body: some View {
        if let runner = model.runner,
           let history = model.historyMenuModel {
            VStack(spacing: 0) {
                CaptureMenuBar(model:model)
                HistoryMenuView(history: history, openPanelAction: model.toggleHistoryPanel,
                                closeAction: model.dismissMenu, beforePasteAction: model.dismissMenu,
                                pinImageAction: model.pinHistory)

                MonitoringFooterView(
                    runner: runner,
                    startAction: model.startMonitoring,
                    stopAction: model.stopMonitoring,
                    settingsAction: model.showSettings,
                    quitAction: model.quit
                )
            }
            .frame(width: ForgeClipMetrics.menuWidth)
            .background(ForgeClipStyle.window)
            .tint(ForgeClipStyle.primary)
        } else {
            StartupFailureView(
                message: model.startupError ?? "监听暂不可用",
                quitAction: model.quit
            )
        }
    }
}

struct HistoryMenuView: View {
    @ObservedObject var history: HistoryMenuModel
    var openPanelAction: (() -> Void)? = nil
    var closeAction: (() -> Void)? = nil
    var beforePasteAction: (() -> Void)? = nil
    var pinImageAction: ((HistoryMenuItem) -> Void)? = nil
    var focusSearchRequestID: Int = 0
    @State private var searchText: String = ""
    @State private var searchTask: Task<Void, Never>?
    @State private var itemPendingDeletion: HistoryMenuItem?
    @State private var isDeleteConfirmationPresented = false
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header

            VStack(spacing: 8) {
                ForgeSearchField(
                    placeholder: "搜索历史记录…",
                    text: $searchText,
                    isFocused: $isSearchFocused
                )
                .onChange(of: searchText) { _, value in
                    scheduleSearch(value)
                }
                .onSubmit {
                    searchTask?.cancel()
                    history.updateQuery(searchText)
                }

                HistoryMenuStatusRow(
                    loadedCount: history.items.count,
                    totalCount: history.totalItemCount,
                    isSearching: !trimmedSearchText.isEmpty,
                    canLoadMore: history.canLoadMore,
                    loadMoreAction: history.loadMore
                )

                if let error = history.lastErrorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(ForgeClipStyle.danger)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                historyList

                selectedActionBar
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
        }
        .focusable()
        .focusEffectDisabled()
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
            closeAction?()
        }
        .onChange(of: focusSearchRequestID) { _, _ in
            focusSearch()
        }
        .onAppear {
            if searchText != history.query {
                searchText = history.query
            }
            if focusSearchRequestID > 0 {
                focusSearch()
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(16))
            guard !Task.isCancelled else { return }
            history.refresh()
        }
        .onDisappear { searchTask?.cancel() }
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

    private var header: some View {
        HStack(spacing: 10) {
            Text("ForgeClip")
                .font(.system(size: 15, weight: .semibold))

            Spacer()

            Button {
                openPanelAction?()
            } label: {
                Label("历史面板", systemImage: "rectangle.on.rectangle")
            }
            .buttonStyle(.plain)
            .font(.system(size: 12))
            .foregroundStyle(ForgeClipStyle.accentText)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(ForgeClipStyle.window)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(ForgeClipStyle.outline.opacity(0.32))
                .frame(height: 1)
        }
    }

    private var selectedActionBar: some View {
        HStack(spacing: 7) {
            Button {
                if let selectedItem {
                    _ = history.paste(id: selectedItem.id, shouldTriggerPaste: false)
                }
            } label: {
                Label("复制", systemImage: "doc.on.clipboard")
            }
            .disabled(selectedItem == nil)

            Button {
                pasteSelected(mode: .normal)
            } label: {
                Label("粘贴", systemImage: "arrow.down.doc")
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.return, modifiers: [])
            .disabled(selectedItem == nil)

            if selectedItemIsImage, let selectedItem {
                Button("贴图") { pinImageAction?(selectedItem) }
            } else {
                Button {
                    pasteSelected(mode: .plainText)
                } label: {
                    Label("纯文本", systemImage: "textformat")
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(selectedItem == nil)
            }

            Spacer(minLength: 0)

            ForgeIconButton(
                title: selectedItem?.isPinned == true ? "取消置顶" : "置顶",
                systemImage: selectedPinIcon,
                tint: selectedItem?.isPinned == true ? ForgeClipStyle.pinned : .secondary,
                isDisabled: selectedItem == nil
            ) {
                _ = history.togglePinnedSelected()
            }
            .keyboardShortcut("p", modifiers: .command)

            ForgeIconButton(
                title: "删除记录",
                systemImage: "trash",
                tint: ForgeClipStyle.danger,
                isDisabled: selectedItem == nil
            ) {
                itemPendingDeletion = selectedItem
                isDeleteConfirmationPresented = true
            }
        }
        .font(.system(size: 12))
        .buttonStyle(.bordered)
        .padding(.top, 2)
    }

    @ViewBuilder
    private var historyList: some View {
        if history.items.isEmpty {
            Text(searchText.isEmpty ? "还没有剪贴板记录" : "没有匹配的记录")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 260, alignment: .center)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(history.items) { item in
                        HistoryClipRow(
                            item: item,
                            isSelected: history.selectedItemID == item.id,
                            selectAction: {
                                history.select(id: item.id)
                            },
                            pinAction: {
                                history.setPinned(id: item.id, isPinned: !item.isPinned)
                            },
                            pasteAction: {
                                pasteItem(id: item.id, mode: .normal)
                            },
                            pastePlainAction: {
                                pasteItem(id: item.id, mode: .plainText)
                            }
                        )
                    }

                    if history.canLoadMore {
                        HistoryMenuLoadMoreFooter(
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
                .padding(.vertical, 2)
            }
            .frame(maxHeight: 312)
        }
    }

    private func pasteSelected(mode: PasteMode) {
        beforePasteAction?()
        history.pasteSelected(mode: mode)
    }

    private func pasteItem(id: String, mode: PasteMode) {
        beforePasteAction?()
        history.paste(id: id, mode: mode)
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

    private var selectedPinIcon: String {
        guard let selectedItem else {
            return "pin"
        }

        return selectedItem.isPinned ? "pin.fill" : "pin"
    }

    private var selectedItem: HistoryMenuItem? {
        guard let selectedItemID = history.selectedItemID else {
            return nil
        }

        return history.items.first { $0.id == selectedItemID }
    }

    private var selectedItemIsImage: Bool {
        selectedItem?.contentTypeLabel.lowercased() == "image"
    }

    private var trimmedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct HistoryMenuStatusRow: View {
    var loadedCount: Int
    var totalCount: Int
    var isSearching: Bool
    var canLoadMore: Bool
    var loadMoreAction: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Label(countText, systemImage: isSearching ? "line.3.horizontal.decrease.circle" : "tray.full")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Label(HistoryShortcutHints.showHistoryPanel, systemImage: "keyboard")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .help("显示历史面板")

            Spacer(minLength: 0)

            if canLoadMore {
                Button(action: loadMoreAction) {
                    Label("加载更多", systemImage: "arrow.down.circle")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(ForgeClipStyle.primary)
                .help("加载更多")
            }
        }
        .frame(height: 18)
    }

    private var countText: String {
        let noun = isSearching ? "条匹配" : "条记录"
        return "已加载 \(loadedCount) / \(totalCount) \(noun)"
    }
}

private struct HistoryMenuLoadMoreFooter: View {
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
            .padding(.vertical, 8)
            .foregroundStyle(ForgeClipStyle.primary)
            .background(ForgeClipStyle.surfaceLow.opacity(0.54), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .help("加载更多")
    }
}

struct HistoryClipRow: View {
    var item: HistoryMenuItem
    var isSelected: Bool
    var selectAction: () -> Void
    var pinAction: () -> Void
    var pasteAction: () -> Void
    var pastePlainAction: () -> Void
    @State private var isHovering = false
    @Environment(\.controlActiveState) private var controlActiveState

    var body: some View {
        let visual = ClipContentTypeVisual.forItem(item)
        let activeSelection = isSelected && controlActiveState == .active

        HStack(alignment: .center, spacing: 12) {
            Image(systemName: visual.systemImage)
                .font(.system(size: 16))
                .foregroundStyle(activeSelection ? ForgeClipStyle.primary : visual.tint)
                .frame(width: 28, height: 28)
                .background(activeSelection ? ForgeClipStyle.onAccent : ForgeClipStyle.surfaceRaised, in: RoundedRectangle(cornerRadius: 6))

            VStack(alignment: .leading, spacing: 2) {
                Text(item.preview.isEmpty ? "（空文本）" : item.preview)
                    .font(.system(size: 13, design: isCodeLike ? .monospaced : .default))
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Text(item.sourceLabel)
                        .font(.system(size: 12))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text("·")
                    Text(relativeTime)
                        .font(.system(size: 12))
                }
                .foregroundStyle(activeSelection ? ForgeClipStyle.onAccent : ForgeClipStyle.inkSecondary)
            }

            Spacer(minLength: 0)

            VStack(alignment: .trailing, spacing: 2) {
                if item.isPinned {
                    Image(systemName: "pin.fill")
                }
                if item.copyCount > 1 {
                    Text("×\(item.copyCount)")
                }
            }
            .font(.system(size: 11))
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
            Button("粘贴", action: pasteAction)
            if item.contentTypeLabel.lowercased() != "image" {
                Button("纯文本粘贴", action: pastePlainAction)
            }
            Button(item.isPinned ? "取消置顶" : "置顶", action: pinAction)
        }
    }

    private var isCodeLike: Bool {
        ["code", "shell", "json", "log"].contains(item.contentTypeLabel.lowercased())
    }

    private var relativeTime: String {
        RelativeTimeLabel.text(for: item.lastCopiedAt)
    }

    private var rowBackground: Color {
        if isSelected {
            return controlActiveState == .active ? ForgeClipStyle.primary : ForgeClipStyle.selectionInactive
        }
        if item.isPinned { return ForgeClipStyle.selection }
        if isHovering {
            return ForgeClipStyle.fillHover
        }
        return Color.clear
    }
}

struct MonitoringFooterView: View {
    @ObservedObject var runner: ClipboardPollingRunner
    var startAction: () -> Void
    var stopAction: () -> Void
    var settingsAction: () -> Void
    var quitAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Circle()
                    .fill(runner.status.isRunning ? ForgeClipStyle.success : ForgeClipStyle.warning)
                    .frame(width: 7, height: 7)

                Text(runner.status.isRunning ? "监听中" : "已暂停")
                    .font(.system(size: 12, weight: .semibold))

                Spacer()
                Text("仅存储在本机")
                    .font(.system(size: 11))
                    .foregroundStyle(ForgeClipStyle.inkSecondary)
            }
            .padding(.bottom, 4)

            Text("已记录 \(runner.status.recordedCount) · 已跳过 \(runner.status.skippedCount)")
            .font(.system(size: 11))
            .foregroundStyle(ForgeClipStyle.inkSecondary)

            if let error = runner.status.lastErrorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(ForgeClipStyle.danger)
                    .lineLimit(2)
            }

            Divider()
                .padding(.vertical, 8)

            footerAction(
                runner.status.isRunning ? "暂停监听" : "恢复监听",
                systemImage: runner.status.isRunning ? "pause" : "play"
            ) {
                if runner.status.isRunning { stopAction() } else { startAction() }
            }
            footerAction("设置…", systemImage: "gearshape", action: settingsAction)
            footerAction("退出 ForgeClip", systemImage: "power", action: quitAction)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(ForgeClipStyle.window)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(ForgeClipStyle.outline.opacity(0.32))
                .frame(height: 1)
        }
    }

    private func footerAction(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 13))
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct StartupFailureView: View {
    var message: String
    var quitAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ForgeClip")
                .font(.headline)
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(3)

            Divider()

            Button(action: quitAction) {
                Label("退出 ForgeClip", systemImage: "power")
            }
        }
        .padding(12)
        .frame(width: 320)
    }
}
