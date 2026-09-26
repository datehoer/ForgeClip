import AppKit
import ForgeClipAppSupport
import ForgeClipCore
import SwiftUI

@MainActor
final class HistoryPanelController: NSObject, NSWindowDelegate {
    private let history: HistoryMenuModel
    private let panelModel: HistoryPanelModel
    private let runner: ClipboardPollingRunner
    private let databasePath: String
    private var panel: NSPanel?

    init(
        history: HistoryMenuModel,
        panelModel: HistoryPanelModel,
        runner: ClipboardPollingRunner,
        databasePath: String
    ) {
        self.history = history
        self.panelModel = panelModel
        self.runner = runner
        self.databasePath = databasePath
    }

    func toggle() {
        if panelModel.isPresented {
            hide()
        } else {
            show()
        }
    }

    func show() {
        panelModel.show()
        let panel = panel ?? makePanel()
        centerOnCurrentScreen(panel)
        _ = NSApp.setActivationPolicy(.accessory)
        NSApp.activate(ignoringOtherApps: true)
        panel.orderFrontRegardless()
        panel.makeKey()
    }

    func hide() {
        panelModel.hide()
        panel?.orderOut(nil)
        _ = NSApp.setActivationPolicy(.accessory)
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
            closeAction: { [weak self] in
                self?.hide()
            },
            beforePasteAction: { [weak self] in
                self?.hide()
            }
        )

        let hostingController = NSHostingController(rootView: rootView)
        let panel = HistoryPanelWindow(
            contentRect: NSRect(x: 0, y: 0, width: 980, height: 640),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = "ForgeClip History"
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
    @ObservedObject var runner: ClipboardPollingRunner
    var databasePath: String
    var closeAction: () -> Void
    var beforePasteAction: () -> Void
    @State private var searchText: String = ""
    @State private var filter: HistoryPanelFilter = .all
    @State private var isClearHistoryConfirmationPresented = false
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        HStack(spacing: 0) {
            sidebar

            VStack(spacing: 0) {
                topBar

                HStack(spacing: 0) {
                    listPane
                        .frame(width: 360)

                    Divider()

                    detailPane
                }

                statusBar
            }
        }
        .frame(width: 980, height: 640)
        .background(.regularMaterial)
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
            history.updateQuery(value)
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
            history.refresh()
            focusSearch()
        }
        .confirmationDialog(
            "Clear all history?",
            isPresented: $isClearHistoryConfirmationPresented,
            titleVisibility: .visible
        ) {
            Button("Clear All History", role: .destructive) {
                _ = history.clearAllHistory()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Deletes every ForgeClip history record, including pinned clips. The current system clipboard is not changed.")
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
                Text("F")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 32, height: 32)
                    .background(ForgeClipStyle.primary, in: Circle())

                VStack(alignment: .leading, spacing: 1) {
                    Text("ForgeClip")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Local Clipboard")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(18)

            VStack(spacing: 4) {
                ForEach(HistoryPanelFilter.allCases) { item in
                    Button {
                        filter = item
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: item.systemImage)
                                .font(.system(size: 15, weight: .medium))
                                .frame(width: 18)
                            Text(item.title)
                                .font(.system(size: 14, weight: filter == item ? .semibold : .regular))
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity, minHeight: HistoryPanelSidebarLayout.filterRowHeight, alignment: .leading)
                        .foregroundStyle(filter == item ? Color.white : Color.primary)
                        .background(filter == item ? ForgeClipStyle.primary : Color.clear, in: RoundedRectangle(cornerRadius: HistoryPanelSidebarLayout.filterCornerRadius))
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
                sidebarUtilityRow(title: "Settings", systemImage: "gearshape")
                sidebarUtilityRow(title: "Help", systemImage: "questionmark.circle")
            }
            .padding(10)
        }
        .frame(width: HistoryPanelSidebarLayout.sidebarWidth)
        .background(ForgeClipStyle.surfaceLow.opacity(0.46))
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
        .frame(height: 36)
        .foregroundStyle(.secondary)
        .background(Color.clear, in: RoundedRectangle(cornerRadius: 8))
    }

    private var topBar: some View {
        VStack(spacing: 12) {
            ForgeSearchField(
                placeholder: "Search clipboard...",
                text: $searchText,
                isFocused: $isSearchFocused,
                showsShortcutHint: true
            )

            HStack(spacing: 8) {
                ForEach(HistoryPanelFilter.chipCases) { chip in
                    Button {
                        filter = chip
                    } label: {
                        Text(chip.chipTitle)
                            .font(.system(size: 12, weight: filter == chip ? .semibold : .regular))
                            .padding(.horizontal, 12)
                            .frame(height: 28)
                            .foregroundStyle(filter == chip ? Color.white : Color.primary)
                            .background(filter == chip ? ForgeClipStyle.primary : ForgeClipStyle.surfaceLow, in: Capsule())
                            .overlay {
                                Capsule()
                                    .stroke(filter == chip ? Color.clear : ForgeClipStyle.outline.opacity(0.34), lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                if !searchText.isEmpty {
                    Text("\(filteredItems.count) results")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .background(ForgeClipStyle.surface.opacity(0.62))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(ForgeClipStyle.outline.opacity(0.30))
                .frame(height: 1)
        }
    }

    private var listPane: some View {
        ScrollView {
            LazyVStack(spacing: 6) {
                if filteredItems.isEmpty {
                    Text(searchText.isEmpty ? "No clips in this category" : "No matches")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 420)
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
                            copyAction: {
                                history.paste(id: item.id, shouldTriggerPaste: false)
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
            .padding(10)
        }
        .background(ForgeClipStyle.surface.opacity(0.42))
    }

    @ViewBuilder
    private var detailPane: some View {
        if let item = selectedItem {
            let visual = ClipContentTypeVisual.forItem(item)
            let itemImageURL = imageURL(for: item)

            VStack(spacing: 0) {
                HStack(alignment: .center, spacing: 12) {
                    if let itemImageURL = itemImageURL {
                        LocalImagePreview(url: itemImageURL, cornerRadius: 12)
                            .frame(width: 46, height: 46)
                    } else {
                        Image(systemName: visual.systemImage)
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(visual.tint)
                            .frame(width: 46, height: 46)
                            .background(ForgeClipStyle.surfaceLow, in: RoundedRectangle(cornerRadius: 12))
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            Text(item.preview.isEmpty ? "(empty text)" : item.preview)
                                .font(.system(size: 18, weight: .semibold))
                                .lineLimit(1)
                            ClipTypeBadge(label: item.contentTypeLabel, tint: visual.tint)
                        }
                        Text(detailSubtitle(for: item))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    Button {
                        history.paste(id: item.id, shouldTriggerPaste: false)
                    } label: {
                        Label("Copy", systemImage: "doc.on.clipboard")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        beforePasteAction()
                        history.paste(id: item.id, mode: .normal)
                    } label: {
                        Label("Paste", systemImage: "arrow.down.doc")
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: [])
                }
                .padding(22)
                .background(ForgeClipStyle.surface.opacity(0.55))
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(ForgeClipStyle.outline.opacity(0.30))
                        .frame(height: 1)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(previewTitle(for: item))
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .textCase(.uppercase)

                                Spacer()

                                ForgeIconButton(title: item.isPinned ? "Unpin" : "Pin", systemImage: item.isPinned ? "pin.fill" : "pin", tint: item.isPinned ? ForgeClipStyle.pinned : .secondary) {
                                    history.setPinned(id: item.id, isPinned: !item.isPinned)
                                }

                                if !isImage(item) {
                                    ForgeIconButton(title: "Paste Plain", systemImage: "textformat", tint: .secondary) {
                                        beforePasteAction()
                                        history.paste(id: item.id, mode: .plainText)
                                    }
                                    .keyboardShortcut(.return, modifiers: .command)
                                }
                            }

                            if let itemImageURL = itemImageURL {
                                LocalImagePreview(url: itemImageURL, cornerRadius: 12)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 300)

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
                        .padding(18)
                        .background(previewBackground(for: item), in: RoundedRectangle(cornerRadius: 14))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(ForgeClipStyle.outline.opacity(0.24), lineWidth: 1)
                        }

                        HStack(spacing: 14) {
                            detailCard(title: "Copy Count", value: "\(item.copyCount)", systemImage: "doc.on.doc")
                            detailCard(title: "Paste Count", value: "\(item.pasteCount)", systemImage: "arrow.down.doc")
                            detailCard(title: "Pinned", value: item.isPinned ? "Yes" : "No", systemImage: "pin")
                        }
                    }
                    .padding(22)
                }
            }
        } else {
            Text("No clip selected")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func detailCard(title: String, value: String, systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 18, weight: .semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(ForgeClipStyle.surface.opacity(0.72), in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(ForgeClipStyle.outline.opacity(0.22), lineWidth: 1)
        }
    }

    private var statusBar: some View {
        HStack(spacing: 12) {
            Text("\(filteredItems.count) / \(history.items.count) clips")
            Rectangle()
                .fill(ForgeClipStyle.outline.opacity(0.5))
                .frame(width: 1, height: 12)
            Label(HistoryShortcutHints.showHistoryPanel, systemImage: "keyboard")
                .help("Show or Hide History Panel")
            Rectangle()
                .fill(ForgeClipStyle.outline.opacity(0.5))
                .frame(width: 1, height: 12)
            Text(databasePath)
                .lineLimit(1)
                .truncationMode(.middle)

            Button {
                isClearHistoryConfirmationPresented = true
            } label: {
                Label("Clear History...", systemImage: "trash")
                    .labelStyle(.titleAndIcon)
                    .font(.system(size: 11, weight: .medium))
                    .padding(.horizontal, 8)
                    .frame(height: 22)
                    .contentShape(RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
            .foregroundStyle(history.items.isEmpty ? Color.secondary.opacity(0.5) : ForgeClipStyle.danger)
            .background(
                (history.items.isEmpty ? Color.secondary.opacity(0.04) : ForgeClipStyle.danger.opacity(0.08)),
                in: RoundedRectangle(cornerRadius: 6)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(history.items.isEmpty ? Color.clear : ForgeClipStyle.danger.opacity(0.16), lineWidth: 1)
            }
            .disabled(history.items.isEmpty)

            Spacer()

            Circle()
                .fill(runner.status.isRunning ? ForgeClipStyle.success : Color.secondary)
                .frame(width: 8, height: 8)
            Text(runner.status.isRunning ? "Monitoring Active" : "Monitoring Paused")
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .frame(height: 30)
        .background(ForgeClipStyle.surfaceLow.opacity(0.72))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(ForgeClipStyle.outline.opacity(0.30))
                .frame(height: 1)
        }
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

    private func focusSearch() {
        DispatchQueue.main.async {
            isSearchFocused = true
        }
    }

    private func relativeTime(for date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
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
        let copied = "\(item.sourceLabel) · copied \(relativeTime(for: item.lastCopiedAt))"
        if let imageSummary = imageSummary(for: item) {
            return "\(copied) · \(imageSummary)"
        }
        return "\(copied) · \(item.content.count) chars"
    }

    private func formattedByteCount(_ byteCount: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(byteCount), countStyle: .file)
    }

    private func previewTitle(for item: HistoryMenuItem) -> String {
        switch item.contentTypeLabel.lowercased() {
        case "image":
            return "Image Preview"
        case "code", "shell", "json":
            return "Code Preview"
        case "url":
            return "URL Preview"
        default:
            return "Text Preview"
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
            return Color.white.opacity(0.92)
        default:
            return Color.primary
        }
    }

    private func previewBackground(for item: HistoryMenuItem) -> Color {
        switch item.contentTypeLabel.lowercased() {
        case "code", "shell", "json", "log":
            return Color(red: 0.11, green: 0.11, blue: 0.12)
        default:
            return ForgeClipStyle.surfaceHigh.opacity(0.82)
        }
    }
}

private struct LocalImagePreview: View {
    var url: URL
    var cornerRadius: CGFloat = 8

    var body: some View {
        Group {
            if let image = NSImage(contentsOf: url) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Image(systemName: "photo")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(ForgeClipStyle.success)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(ForgeClipStyle.surfaceHigh.opacity(0.82), in: RoundedRectangle(cornerRadius: cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(ForgeClipStyle.outline.opacity(0.24), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}

private struct PanelClipRow: View {
    var item: HistoryMenuItem
    var isSelected: Bool
    var imageURL: URL?
    var selectAction: () -> Void
    var pinAction: () -> Void
    var copyAction: () -> Void
    @State private var isHovering = false

    var body: some View {
        let visual = ClipContentTypeVisual.forItem(item)

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                if let imageURL = imageURL {
                    LocalImagePreview(url: imageURL, cornerRadius: 7)
                        .frame(width: 42, height: 42)
                } else {
                    Image(systemName: visual.systemImage)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.9) : visual.tint)
                        .frame(width: 18)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.preview.isEmpty ? "(empty text)" : item.preview)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .lineLimit(2)
                    if imageURL == nil {
                        Text(item.content)
                            .font(item.contentTypeLabel.lowercased() == "text" ? .system(size: 12) : .system(size: 12, design: .monospaced))
                            .foregroundStyle(isSelected ? Color.white.opacity(0.75) : Color.secondary)
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 0)

                VStack(alignment: .trailing, spacing: 7) {
                    HStack(spacing: 2) {
                        ForgeIconButton(
                            title: "Copy",
                            systemImage: "doc.on.clipboard",
                            tint: isSelected ? Color.white.opacity(0.82) : .secondary
                        ) {
                            copyAction()
                        }

                        ForgeIconButton(
                            title: item.isPinned ? "Unpin" : "Pin",
                            systemImage: item.isPinned ? "pin.fill" : "pin",
                            tint: item.isPinned ? ForgeClipStyle.pinned : (isSelected ? Color.white.opacity(0.82) : .secondary)
                        ) {
                            pinAction()
                        }
                    }
                    .opacity(isSelected || isHovering ? 1 : 0)

                    ClipTypeBadge(label: item.contentTypeLabel, tint: visual.tint, isSelected: isSelected)
                }
            }

            HStack {
                Text(item.sourceLabel)
                Spacer()
                Text(relativeTime(for: item.lastCopiedAt))
            }
            .font(.system(size: 11))
            .foregroundStyle(isSelected ? Color.white.opacity(0.72) : Color.secondary)
        }
        .padding(.vertical, 11)
        .padding(.horizontal, 12)
        .background(isSelected ? ForgeClipStyle.primary : (isHovering ? ForgeClipStyle.surfaceLow.opacity(0.72) : Color.clear), in: RoundedRectangle(cornerRadius: 11))
        .overlay {
            RoundedRectangle(cornerRadius: 11)
                .stroke(isHovering && !isSelected ? ForgeClipStyle.outline.opacity(0.28) : Color.clear, lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 11))
        .onTapGesture(perform: selectAction)
        .onHover { hovering in
            isHovering = hovering
        }
    }

    private func relativeTime(for date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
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
                Text("Load More")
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
        .help("Load More")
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
            return "All Clips"
        case .pinned:
            return "Pinned"
        case .code:
            return "Code"
        case .links:
            return "Links"
        case .images:
            return "Images"
        case .text:
            return "Text"
        }
    }

    var chipTitle: String {
        switch self {
        case .all:
            return "All Types"
        case .links:
            return "URLs"
        case .images:
            return "Images"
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
