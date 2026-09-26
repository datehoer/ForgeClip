import ForgeClipAppSupport
import ForgeClipCore
import SwiftUI

struct MenuBarContentView: View {
    @ObservedObject var model: ForgeClipAppModel

    var body: some View {
        if let runner = model.runner,
           let history = model.historyMenuModel {
            VStack(spacing: 0) {
                HistoryMenuView(history: history)

                MonitoringFooterView(
                    runner: runner,
                    databasePath: model.databasePath,
                    startAction: model.startMonitoring,
                    stopAction: model.stopMonitoring,
                    quitAction: model.quit
                )
            }
            .frame(width: 430)
            .frame(minHeight: 570)
            .background(.regularMaterial)
        } else {
            StartupFailureView(
                message: model.startupError ?? "Monitoring unavailable",
                quitAction: model.quit
            )
        }
    }
}

struct HistoryMenuView: View {
    @ObservedObject var history: HistoryMenuModel
    var closeAction: (() -> Void)? = nil
    var beforePasteAction: (() -> Void)? = nil
    var focusSearchRequestID: Int = 0
    @State private var searchText: String = ""
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header

            VStack(spacing: 12) {
                ForgeSearchField(
                    placeholder: "Search history...",
                    text: $searchText,
                    isFocused: $isSearchFocused
                )
                .onChange(of: searchText) { _, value in
                    history.updateQuery(value)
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
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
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
            history.refresh()
            if focusSearchRequestID > 0 {
                focusSearch()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(ForgeClipStyle.primary)

            Text("ForgeClip")
                .font(.system(size: 18, weight: .semibold))

            Spacer()

            ForgeIconButton(
                title: "Paste Selected",
                systemImage: "doc.on.clipboard",
                tint: .secondary,
                isDisabled: history.selectedItemID == nil
            ) {
                pasteSelected(mode: .normal)
            }
            .keyboardShortcut(.return, modifiers: [])

            ForgeIconButton(
                title: "Paste Selected Plain",
                systemImage: "textformat",
                tint: .secondary,
                isDisabled: history.selectedItemID == nil || selectedItemIsImage
            ) {
                pasteSelected(mode: .plainText)
            }
            .keyboardShortcut(.return, modifiers: .command)

            ForgeIconButton(
                title: "Toggle Pin",
                systemImage: selectedPinIcon,
                tint: selectedPinIcon == "pin.fill" ? ForgeClipStyle.pinned : .secondary,
                isDisabled: history.selectedItemID == nil
            ) {
                history.togglePinnedSelected()
            }
            .keyboardShortcut("p", modifiers: .command)

            ForgeIconButton(title: "Focus Search", systemImage: "magnifyingglass") {
                focusSearch()
            }
            .keyboardShortcut("f", modifiers: .command)

            ForgeIconButton(title: "Refresh", systemImage: "arrow.clockwise") {
                history.refresh()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(ForgeClipStyle.surface.opacity(0.62))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(ForgeClipStyle.outline.opacity(0.32))
                .frame(height: 1)
        }
    }

    @ViewBuilder
    private var historyList: some View {
        if history.items.isEmpty {
            Text(searchText.isEmpty ? "No clipboard history yet" : "No matches")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 260, alignment: .center)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 5) {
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
            .frame(maxHeight: 360)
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
                .help("Show History Panel")

            Spacer(minLength: 0)

            if canLoadMore {
                Button(action: loadMoreAction) {
                    Label("Load More", systemImage: "arrow.down.circle")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(ForgeClipStyle.primary)
                .help("Load More")
            }
        }
        .frame(height: 18)
    }

    private var countText: String {
        let noun = isSearching ? "matches" : (totalCount == 1 ? "clip" : "clips")
        return "\(loadedCount) / \(totalCount) \(noun)"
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
                Text("Load More")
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
        .help("Load More")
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

    var body: some View {
        let visual = ClipContentTypeVisual.forItem(item)

        HStack(alignment: .center, spacing: 10) {
            Image(systemName: visual.systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isSelected ? Color.white.opacity(0.92) : visual.tint)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 6) {
                Text(item.preview.isEmpty ? "(empty text)" : item.preview)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                    .lineLimit(2)
                    .textSelection(.enabled)

                HStack(spacing: 8) {
                    ClipTypeBadge(label: item.contentTypeLabel, tint: visual.tint, isSelected: isSelected)

                    Text(item.sourceLabel)
                        .font(.system(size: 12))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.72) : Color.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Spacer(minLength: 0)

                    Label("\(item.copyCount)", systemImage: "doc.on.doc")
                        .labelStyle(.titleAndIcon)
                        .font(.system(size: 11))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.72) : Color.secondary)

                    Label("\(item.pasteCount)", systemImage: "arrow.down.doc")
                        .labelStyle(.titleAndIcon)
                        .font(.system(size: 11))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.72) : Color.secondary)
                }
            }

            HStack(spacing: 1) {
                ForgeIconButton(
                    title: item.isPinned ? "Unpin" : "Pin",
                    systemImage: item.isPinned ? "pin.fill" : "pin",
                    tint: item.isPinned ? ForgeClipStyle.pinned : (isSelected ? Color.white.opacity(0.82) : .secondary)
                ) {
                    pinAction()
                }

                ForgeIconButton(
                    title: "Paste",
                    systemImage: "doc.on.clipboard",
                    tint: isSelected ? Color.white.opacity(0.82) : .secondary
                ) {
                    pasteAction()
                }

                ForgeIconButton(
                    title: "Paste Plain",
                    systemImage: "textformat",
                    tint: isSelected ? Color.white.opacity(0.82) : .secondary,
                    isDisabled: item.contentTypeLabel.lowercased() == "image"
                ) {
                    pastePlainAction()
                }
            }
            .opacity(isSelected || isHovering ? 1 : 0.62)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background {
            RoundedRectangle(cornerRadius: 9)
                .fill(rowBackground)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 9)
                .stroke(isHovering && !isSelected ? ForgeClipStyle.outline.opacity(0.25) : Color.clear, lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 9))
        .onTapGesture(perform: selectAction)
        .onHover { hovering in
            isHovering = hovering
        }
    }

    private var rowBackground: Color {
        if isSelected {
            return ForgeClipStyle.primary
        }
        if isHovering {
            return ForgeClipStyle.surfaceLow.opacity(0.72)
        }
        return Color.clear
    }
}

struct MonitoringFooterView: View {
    @ObservedObject var runner: ClipboardPollingRunner
    @Environment(\.openSettings) private var openSettings
    var databasePath: String
    var startAction: () -> Void
    var stopAction: () -> Void
    var quitAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                Circle()
                    .fill(runner.status.isRunning ? ForgeClipStyle.success : Color.secondary)
                    .frame(width: 10, height: 10)

                Text(runner.status.isRunning ? "Monitoring Active" : "Monitoring Paused")
                    .font(.system(size: 13, weight: .medium))

                Spacer()

                ForgeIconButton(
                    title: "Start Monitoring",
                    systemImage: "play.fill",
                    tint: .secondary,
                    isDisabled: runner.status.isRunning
                ) {
                    startAction()
                }

                ForgeIconButton(
                    title: "Stop Monitoring",
                    systemImage: "stop.fill",
                    tint: .secondary,
                    isDisabled: !runner.status.isRunning
                ) {
                    stopAction()
                }

                ForgeIconButton(title: "Settings", systemImage: "gearshape", tint: .secondary) {
                    openSettings()
                }

                ForgeIconButton(title: "Quit ForgeClip", systemImage: "power", tint: ForgeClipStyle.danger) {
                    quitAction()
                }
            }

            HStack(spacing: 16) {
                Text("Polls: \(runner.status.pollCount)")
                Text("Recorded: \(runner.status.recordedCount)")
                Text("Skipped: \(runner.status.skippedCount)")
            }
            .font(.system(size: 12))
            .foregroundStyle(.secondary)

            if let error = runner.status.lastErrorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(ForgeClipStyle.danger)
                    .lineLimit(2)
            }

            Text(databasePath)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary.opacity(0.8))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(ForgeClipStyle.surface.opacity(0.62))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(ForgeClipStyle.outline.opacity(0.32))
                .frame(height: 1)
        }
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
                Label("Quit ForgeClip", systemImage: "power")
            }
        }
        .padding(12)
        .frame(width: 320)
    }
}
