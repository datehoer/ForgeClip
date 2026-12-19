import Combine
import Foundation
import ForgeClipCore

public struct HistoryMenuItem: Equatable, Identifiable {
    public var id: String
    public var content: String
    public var preview: String
    public var contentTypeLabel: String
    public var sourceLabel: String
    public var lastCopiedAt: Date
    public var lastPastedAt: Date?
    public var copyCount: Int
    public var pasteCount: Int
    public var isPinned: Bool
    public var metadataJSON: String?

    public init(clip: ClipItem, previewLimit: Int = 140) {
        id = clip.id
        content = clip.content
        preview = Self.preview(for: clip.content, limit: previewLimit)
        contentTypeLabel = clip.contentType.rawValue
        sourceLabel = clip.sourceAppName ?? clip.sourceBundleID ?? "未知应用"
        lastCopiedAt = clip.lastCopiedAt
        lastPastedAt = clip.lastPastedAt
        copyCount = clip.copyCount
        pasteCount = clip.pasteCount
        isPinned = clip.isPinned
        metadataJSON = clip.metadataJSON
    }

    private static func preview(for content: String, limit: Int) -> String {
        // Stop at the first overflow instead of splitting the full clipboard payload.
        guard limit > 0 else { return "" }
        var result = ""
        var space = false
        var length = 0
        for character in content {
            if character.isWhitespace {
                space = length > 0
                continue
            }
            length += space ? 2 : 1
            if length > limit {
                let dots = min(3, limit)
                return String(result.prefix(limit - dots)) + String(repeating: ".", count: dots)
            }
            if space { result.append(" ") }
            result.append(character)
            space = false
        }
        return result
    }
}

public enum HistorySelectionDirection: Equatable {
    case previous
    case next
}

@MainActor
public final class HistoryMenuModel: ObservableObject {
    @Published public private(set) var query: String = ""
    @Published public private(set) var items: [HistoryMenuItem] = []
    @Published public private(set) var selectedItemID: String?
    @Published public private(set) var canLoadMore: Bool = false
    @Published public private(set) var counts = ClipCounts()
    public var totalItemCount: Int { counts.total }
    @Published public private(set) var lastErrorMessage: String?

    private let clipService: ClipService
    private let pasteService: PasteService
    @Published public private(set) var pasteAfterSelection = true
    @Published public private(set) var showSourceApp = true
    private var limit: Int

    public func applySettings(_ settings: ForgeClipSettings) {
        if pasteAfterSelection != settings.pasteAfterSelection { pasteAfterSelection = settings.pasteAfterSelection }
        if showSourceApp != settings.showSourceApp { showSourceApp = settings.showSourceApp }
        if limit != settings.maxHistoryCount {
            limit = settings.maxHistoryCount
            if !items.isEmpty || canLoadMore { refresh() }
        }
    }

    private let pageSize: Int

    public init(
        clipService: ClipService,
        pasteService: PasteService,
        limit: Int = ForgeClipSettings.defaultMaxHistoryCount,
        pageSize: Int = 50
    ) {
        self.clipService = clipService
        self.pasteService = pasteService
        self.limit = max(0, limit)
        self.pageSize = max(1, pageSize)
    }

    @Published public private(set) var quickItems: [HistoryMenuItem] = []
    @Published public private(set) var quickLoadFailed = false

    // A compact popup must not overwrite the full panel's query, pagination or selection.
    public func refreshQuickItems(limit: Int = 3) {
        guard limit > 0 else {
            if !quickItems.isEmpty { quickItems = [] }
            if quickLoadFailed { quickLoadFailed = false }
            return
        }
        do {
            let latest = try clipService.latestCopies(limit: limit).map { HistoryMenuItem(clip: $0) }
            if quickItems != latest { quickItems = latest }
            if quickLoadFailed { quickLoadFailed = false }
        } catch {
            quickItems = []
            quickLoadFailed = true
        }
    }

    public func refresh() {
        load(query: query, reset: true)
    }

    public func updateQuery(_ query: String) {
        self.query = query
        load(query: query, reset: true)
    }

    public func loadMore() {
        guard canLoadMore else {
            return
        }

        load(query: query, reset: false)
    }

    public func select(id: String?) {
        guard let id else {
            selectedItemID = nil
            return
        }

        if items.contains(where: { $0.id == id }) {
            selectedItemID = id
        }
    }

    public func moveSelection(_ direction: HistorySelectionDirection) {
        guard !items.isEmpty else {
            selectedItemID = nil
            return
        }

        let currentIndex = selectedItemID.flatMap { selectedID in
            items.firstIndex { $0.id == selectedID }
        } ?? 0

        let nextIndex: Int
        switch direction {
        case .previous:
            nextIndex = max(0, currentIndex - 1)
        case .next:
            nextIndex = min(items.count - 1, currentIndex + 1)
        }

        selectedItemID = items[nextIndex].id
    }

    @discardableResult
    public func paste(
        id: String,
        mode: PasteMode = .normal,
        shouldTriggerPaste: Bool? = nil,
        now: Date = Date()
    ) -> PasteResult? {
        do {
            let result = try pasteService.paste(
                id: id,
                mode: mode,
                shouldTriggerPaste: shouldTriggerPaste ?? (mode == .plainText || pasteAfterSelection),
                now: now
            )
            // A paste changes counters, not the copy order or current search page.
            if case .pasted(let clip) = result {
                let updated = HistoryMenuItem(clip: clip)
                if let index = items.firstIndex(where: { $0.id == id }) { items[index] = updated }
                if let index = quickItems.firstIndex(where: { $0.id == id }) { quickItems[index] = updated }
                if lastErrorMessage != nil { lastErrorMessage = nil }
            } else {
                quickItems.removeAll { $0.id == id }
                refresh()
            }
            return result
        } catch {
            lastErrorMessage = "无法粘贴记录：\(String(describing: type(of: error)))"
            return nil
        }
    }

    @discardableResult
    public func pasteSelected(
        mode: PasteMode = .normal,
        shouldTriggerPaste: Bool? = nil,
        now: Date = Date()
    ) -> PasteResult? {
        guard let selectedItemID else {
            return nil
        }

        return paste(
            id: selectedItemID,
            mode: mode,
            shouldTriggerPaste: shouldTriggerPaste,
            now: now
        )
    }

    @discardableResult
    public func setPinned(id: String, isPinned: Bool) -> ClipItem? {
        do {
            let updated = try clipService.setPinned(id: id, isPinned: isPinned)
            refresh()
            if updated != nil {
                selectedItemID = id
            }
            return updated
        } catch {
            lastErrorMessage = "无法更新置顶状态：\(String(describing: type(of: error)))"
            return nil
        }
    }

    @discardableResult
    public func togglePinnedSelected() -> ClipItem? {
        guard let selectedItemID,
              let selectedItem = items.first(where: { $0.id == selectedItemID })
        else {
            return nil
        }

        return setPinned(id: selectedItemID, isPinned: !selectedItem.isPinned)
    }

    @discardableResult
    public func delete(id: String) -> Bool {
        do {
            let deleted = try clipService.delete(id: id)
            if deleted {
                refresh()
            }
            lastErrorMessage = nil
            return deleted
        } catch {
            lastErrorMessage = "无法删除记录：\(String(describing: type(of: error)))"
            return false
        }
    }

    @discardableResult
    public func clearAllHistory() -> Int? {
        do {
            let deletedCount = try clipService.clear(includePinned: true)
            refresh()
            lastErrorMessage = nil
            return deletedCount
        } catch {
            lastErrorMessage = "无法清空历史记录：\(String(describing: type(of: error)))"
            return nil
        }
    }

    private func load(query: String, reset: Bool) {
        do {
            let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if reset { counts = try clipService.counts(query: trimmedQuery) }
            let matchingCount = counts.total

            let offset = reset ? 0 : items.count
            // Storage limits apply to unpinned items only. Always keep pins reachable.
            let loadableCount = counts.pinned + min(limit, max(0, matchingCount - counts.pinned))
            let remainingCount = max(0, loadableCount - offset)
            guard remainingCount > 0 else {
                if reset {
                    items = []
                    selectedItemID = nil
                }
                canLoadMore = false
                lastErrorMessage = nil
                return
            }

            let visibleLimit = min(pageSize, remainingCount)
            let clips: [ClipItem]
            if trimmedQuery.isEmpty {
                clips = try clipService.recent(limit: visibleLimit, offset: offset)
            } else {
                clips = try clipService.search(query: trimmedQuery, limit: visibleLimit, offset: offset)
            }
            let previousSelection = selectedItemID
            let visibleItems = clips.map { HistoryMenuItem(clip: $0) }
            if reset {
                items = visibleItems
            } else {
                items.append(contentsOf: visibleItems)
            }
            canLoadMore = offset + visibleItems.count < loadableCount
            reconcileSelection(previousSelection: previousSelection)
            lastErrorMessage = nil
        } catch {
            if reset {
                items = []
                selectedItemID = nil
                canLoadMore = false
                counts = ClipCounts()
            }
            lastErrorMessage = "无法加载历史记录：\(String(describing: type(of: error)))"
        }
    }

    private func reconcileSelection(previousSelection: String?) {
        if let previousSelection,
           items.contains(where: { $0.id == previousSelection }) {
            selectedItemID = previousSelection
            return
        }

        selectedItemID = items.first?.id
    }
}
