import Foundation
import GRDB

public final class SQLiteClipStore: ClipStore {
    private let dbQueue: DatabaseQueue
    private let jsonEncoder = JSONEncoder()
    private let jsonDecoder = JSONDecoder()

    public init(path: String) throws {
        let url = URL(fileURLWithPath: path)
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        self.dbQueue = try DatabaseQueue(path: path)
        try ForgeClipDatabase.migrate(dbQueue)
    }

    public init(dbQueue: DatabaseQueue) throws {
        self.dbQueue = dbQueue
        try ForgeClipDatabase.migrate(dbQueue)
    }

    public func allItems() throws -> [ClipItem] {
        try dbQueue.read { db in
            let rows = try Row.fetchAll(db, sql: "SELECT * FROM clips")
            return try rows.map(decodeItem)
        }
    }

    public func itemCount() throws -> Int {
        try dbQueue.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM clips") ?? 0
        }
    }

    public func unpinnedItemCount() throws -> Int {
        try dbQueue.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM clips WHERE is_pinned = 0") ?? 0
        }
    }

    public func oldestUnpinnedItems(limit: Int) throws -> [ClipItem] {
        guard limit > 0 else { return [] }
        return try dbQueue.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT * FROM clips
                WHERE is_pinned = 0
                ORDER BY last_copied_at ASC, created_at ASC
                LIMIT ?
                """,
                arguments: [limit]
            )
            return try rows.map(decodeItem)
        }
    }

    public func searchItemCount(query: String) throws -> Int {
        try counts(query: query).total
    }

    // Count all matching rows without fetching clipboard contents or decoding more pages.
    public func counts(query: String) throws -> ClipCounts {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = "%\(Self.escapedLikePattern(term))%"
        let predicate = term.isEmpty ? "" : """
            WHERE content COLLATE NOCASE LIKE ? ESCAPE '\\'
               OR content_type COLLATE NOCASE LIKE ? ESCAPE '\\'
               OR source_app COLLATE NOCASE LIKE ? ESCAPE '\\'
               OR source_bundle_id COLLATE NOCASE LIKE ? ESCAPE '\\'
            """
        return try dbQueue.read { db in
            let rows = try Row.fetchAll(db, sql: """
                SELECT content_type, COUNT(*) AS n, SUM(is_pinned) AS pinned FROM clips
                \(predicate)
                GROUP BY content_type
                """, arguments: term.isEmpty ? [] : [pattern, pattern, pattern, pattern])
            var result = ClipCounts()
            for row in rows {
                if let type = ClipContentType(rawValue: row["content_type"]) {
                    result.byType[type] = row["n"]
                }
                result.pinned += row["pinned"] as Int
            }
            return result
        }
    }

    public func latestCopies(limit: Int) throws -> [ClipItem] {
        guard limit > 0 else { return [] }
        return try dbQueue.read { db in
            try Row.fetchAll(db,
                sql: "SELECT * FROM clips ORDER BY last_copied_at DESC, created_at DESC LIMIT ?",
                arguments: [limit]).map(decodeItem)
        }
    }

    public func recentItems(limit: Int, offset: Int = 0) throws -> [ClipItem] {
        let safeLimit = max(0, limit)
        guard safeLimit > 0 else {
            return []
        }

        return try dbQueue.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT * FROM clips
                ORDER BY is_pinned DESC, last_copied_at DESC, created_at DESC
                LIMIT ? OFFSET ?
                """,
                arguments: [safeLimit, max(0, offset)]
            )
            return try rows.map(decodeItem)
        }
    }

    public func searchItems(query: String, limit: Int, offset: Int = 0) throws -> [ClipItem] {
        let normalizedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedQuery.isEmpty else {
            return try recentItems(limit: limit, offset: offset)
        }

        let safeLimit = max(0, limit)
        guard safeLimit > 0 else {
            return []
        }

        let pattern = "%\(Self.escapedLikePattern(normalizedQuery))%"
        return try dbQueue.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT * FROM clips
                WHERE content COLLATE NOCASE LIKE ? ESCAPE '\\'
                   OR content_type COLLATE NOCASE LIKE ? ESCAPE '\\'
                   OR source_app COLLATE NOCASE LIKE ? ESCAPE '\\'
                   OR source_bundle_id COLLATE NOCASE LIKE ? ESCAPE '\\'
                ORDER BY is_pinned DESC, last_copied_at DESC, created_at DESC
                LIMIT ? OFFSET ?
                """,
                arguments: [pattern, pattern, pattern, pattern, safeLimit, max(0, offset)]
            )
            return try rows.map(decodeItem)
        }
    }

    public func item(id: String) throws -> ClipItem? {
        try dbQueue.read { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT * FROM clips WHERE id = ?", arguments: [id]) else {
                return nil
            }
            return try decodeItem(row: row)
        }
    }

    public func item(contentHash: String) throws -> ClipItem? {
        try dbQueue.read { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT * FROM clips WHERE content_hash = ?", arguments: [contentHash]) else {
                return nil
            }
            return try decodeItem(row: row)
        }
    }

    public func save(_ item: ClipItem) throws {
        let tagsJSON = try encodeTags(item.tags)

        try dbQueue.write { db in
            try db.execute(
                sql: """
                INSERT INTO clips (
                    id,
                    content,
                    content_hash,
                    content_type,
                    source_app,
                    source_bundle_id,
                    created_at,
                    updated_at,
                    last_copied_at,
                    last_pasted_at,
                    copy_count,
                    paste_count,
                    is_pinned,
                    is_favorite,
                    tags_json,
                    ai_summary,
                    metadata_json
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET
                    content = excluded.content,
                    content_hash = excluded.content_hash,
                    content_type = excluded.content_type,
                    source_app = excluded.source_app,
                    source_bundle_id = excluded.source_bundle_id,
                    created_at = excluded.created_at,
                    updated_at = excluded.updated_at,
                    last_copied_at = excluded.last_copied_at,
                    last_pasted_at = excluded.last_pasted_at,
                    copy_count = excluded.copy_count,
                    paste_count = excluded.paste_count,
                    is_pinned = excluded.is_pinned,
                    is_favorite = excluded.is_favorite,
                    tags_json = excluded.tags_json,
                    ai_summary = excluded.ai_summary,
                    metadata_json = excluded.metadata_json
                """,
                arguments: [
                    item.id,
                    item.content,
                    item.contentHash,
                    item.contentType.rawValue,
                    item.sourceAppName,
                    item.sourceBundleID,
                    item.createdAt.timeIntervalSince1970,
                    item.updatedAt.timeIntervalSince1970,
                    item.lastCopiedAt.timeIntervalSince1970,
                    item.lastPastedAt?.timeIntervalSince1970,
                    item.copyCount,
                    item.pasteCount,
                    item.isPinned,
                    item.isFavorite,
                    tagsJSON,
                    item.aiSummary,
                    item.metadataJSON
                ]
            )
        }
    }

    @discardableResult
    public func delete(id: String) throws -> Bool {
        try dbQueue.write { db in
            try db.execute(sql: "DELETE FROM clips WHERE id = ?", arguments: [id])
            return db.changesCount > 0
        }
    }

    private func decodeItem(row: Row) throws -> ClipItem {
        let rawType: String = row["content_type"]
        guard let contentType = ClipContentType(rawValue: rawType) else {
            throw SQLiteClipStoreError.invalidContentType(rawType)
        }

        let tagsJSON: String = row["tags_json"]
        let tags = try decodeTags(tagsJSON)
        let lastPastedAt: Double? = row["last_pasted_at"]

        return ClipItem(
            id: row["id"],
            content: row["content"],
            contentHash: row["content_hash"],
            contentType: contentType,
            sourceAppName: row["source_app"],
            sourceBundleID: row["source_bundle_id"],
            createdAt: Date(timeIntervalSince1970: row["created_at"]),
            updatedAt: Date(timeIntervalSince1970: row["updated_at"]),
            lastCopiedAt: Date(timeIntervalSince1970: row["last_copied_at"]),
            lastPastedAt: lastPastedAt.map(Date.init(timeIntervalSince1970:)),
            copyCount: row["copy_count"],
            pasteCount: row["paste_count"],
            isPinned: row["is_pinned"],
            isFavorite: row["is_favorite"],
            tags: tags,
            aiSummary: row["ai_summary"],
            metadataJSON: row["metadata_json"]
        )
    }

    private func encodeTags(_ tags: [String]) throws -> String {
        let data = try jsonEncoder.encode(tags)
        return String(decoding: data, as: UTF8.self)
    }

    private func decodeTags(_ tagsJSON: String) throws -> [String] {
        guard let data = tagsJSON.data(using: .utf8) else {
            return []
        }
        return try jsonDecoder.decode([String].self, from: data)
    }

    private static func escapedLikePattern(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }
}

public enum SQLiteClipStoreError: Error, Equatable {
    case invalidContentType(String)
}
