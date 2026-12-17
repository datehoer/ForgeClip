import Foundation

public struct ClipCounts: Equatable {
    public var byType: [ClipContentType: Int] = [:]
    public var pinned = 0
    public var total: Int { byType.values.reduce(0, +) }
    public init() {}
}

public protocol ClipStore {
    func counts(query: String) throws -> ClipCounts
    func allItems() throws -> [ClipItem]
    func itemCount() throws -> Int
    func unpinnedItemCount() throws -> Int
    func oldestUnpinnedItems(limit: Int) throws -> [ClipItem]
    func searchItemCount(query: String) throws -> Int
    func latestCopies(limit: Int) throws -> [ClipItem]
    func recentItems(limit: Int, offset: Int) throws -> [ClipItem]
    func searchItems(query: String, limit: Int, offset: Int) throws -> [ClipItem]
    func item(id: String) throws -> ClipItem?
    func item(contentHash: String) throws -> ClipItem?
    func save(_ item: ClipItem) throws
    @discardableResult
    func delete(id: String) throws -> Bool
}

public extension ClipStore {
    func counts(query: String) throws -> ClipCounts {
        var result = ClipCounts()
        let items = try query.isEmpty ? allItems() : searchItems(query: query, limit: Int.max, offset: 0)
        for item in items {
            result.byType[item.contentType, default: 0] += 1
            if item.isPinned { result.pinned += 1 }
        }
        return result
    }

    func latestCopies(limit: Int) throws -> [ClipItem] {
        guard limit > 0 else { return [] }
        return Array(try allItems().sorted {
            if $0.lastCopiedAt != $1.lastCopiedAt { return $0.lastCopiedAt > $1.lastCopiedAt }
            return $0.createdAt > $1.createdAt
        }.prefix(limit))
    }

    func unpinnedItemCount() throws -> Int {
        try allItems().filter { !$0.isPinned }.count
    }

    func oldestUnpinnedItems(limit: Int) throws -> [ClipItem] {
        guard limit > 0 else { return [] }
        return Array(try allItems()
            .filter { !$0.isPinned }
            .sorted {
                if $0.lastCopiedAt != $1.lastCopiedAt {
                    return $0.lastCopiedAt < $1.lastCopiedAt
                }
                return $0.createdAt < $1.createdAt
            }
            .prefix(limit))
    }

    func itemCount() throws -> Int {
        try allItems().count
    }

    func searchItemCount(query: String) throws -> Int {
        let normalizedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalizedQuery.isEmpty else {
            return try itemCount()
        }

        return try allItems().filter { item in
            itemMatches(item, normalizedQuery: normalizedQuery)
        }.count
    }

    func recentItems(limit: Int, offset: Int = 0) throws -> [ClipItem] {
        let safeLimit = max(0, limit)
        guard safeLimit > 0 else {
            return []
        }

        return Array(
            historySorted(try allItems())
                .dropFirst(max(0, offset))
                .prefix(safeLimit)
        )
    }

    func searchItems(query: String, limit: Int, offset: Int = 0) throws -> [ClipItem] {
        let normalizedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalizedQuery.isEmpty else {
            return try recentItems(limit: limit, offset: offset)
        }

        let matches = try allItems().filter { item in
            itemMatches(item, normalizedQuery: normalizedQuery)
        }

        return Array(
            historySorted(matches)
                .dropFirst(max(0, offset))
                .prefix(max(0, limit))
        )
    }

    private func historySorted(_ items: [ClipItem]) -> [ClipItem] {
        items.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            if lhs.lastCopiedAt != rhs.lastCopiedAt {
                return lhs.lastCopiedAt > rhs.lastCopiedAt
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    private func itemMatches(_ item: ClipItem, normalizedQuery: String) -> Bool {
        item.content.lowercased().contains(normalizedQuery)
            || item.contentType.rawValue.lowercased().contains(normalizedQuery)
            || (item.sourceAppName?.lowercased().contains(normalizedQuery) ?? false)
            || (item.sourceBundleID?.lowercased().contains(normalizedQuery) ?? false)
    }
}

public final class InMemoryClipStore: ClipStore {
    private var itemsByID: [String: ClipItem]

    public init(items: [ClipItem] = []) {
        self.itemsByID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
    }

    public func allItems() throws -> [ClipItem] {
        Array(itemsByID.values)
    }

    public func item(id: String) throws -> ClipItem? {
        itemsByID[id]
    }

    public func item(contentHash: String) throws -> ClipItem? {
        itemsByID.values.first { $0.contentHash == contentHash }
    }

    public func save(_ item: ClipItem) throws {
        itemsByID[item.id] = item
    }

    @discardableResult
    public func delete(id: String) throws -> Bool {
        itemsByID.removeValue(forKey: id) != nil
    }
}
