import Foundation
import GRDB

public final class SQLiteClipStore: ClipStore {
    private let dbQueue: DatabaseQueue
    private let jsonEncoder = JSONEncoder()
    private let jsonDecoder = JSONDecoder()

    public init(path: String, busyTimeout: TimeInterval = 0.1) throws {
        let url = URL(fileURLWithPath: path)
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        var configuration = Configuration()
        configuration.busyMode = busyTimeout > 0 ? .timeout(busyTimeout) : .immediateError
        self.dbQueue = try DatabaseQueue(path: path, configuration: configuration)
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
        try dbQueue.write { db in try save(item, in: db) }
    }

    private func save(_ item: ClipItem, in db: Database) throws {
        let tagsJSON = try encodeTags(item.tags)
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

    public func recordCopy(hash: String, source: SourceApplication, at date: Date, limit: Int,
                           makeItem: () throws -> ClipItem) throws -> ClipItem {
        var createdImage: String?
        do {
            return try dbQueue.write { db in
                try Task.checkCancellation()
                let time = date.timeIntervalSince1970
                try db.execute(sql: """
                    UPDATE clips SET copy_count = copy_count + 1,
                        source_app = CASE WHEN last_copied_at <= ? THEN COALESCE(?, source_app) ELSE source_app END,
                        source_bundle_id = CASE WHEN last_copied_at <= ? THEN COALESCE(?, source_bundle_id) ELSE source_bundle_id END,
                        last_copied_at = MAX(last_copied_at, ?), updated_at = MAX(updated_at, ?)
                    WHERE content_hash = ?
                    """, arguments: [time, source.name, time, source.bundleID, time, time, hash])
                let item: ClipItem
                if db.changesCount == 0 {
                    // Hold the writer lock across asset creation so a pending delete cannot race reuse.
                    item = try makeItem()
                    if item.contentType == .image { createdImage = item.metadataJSON }
                    try save(item, in: db)
                } else {
                    guard let row = try Row.fetchOne(
                        db, sql: "SELECT * FROM clips WHERE content_hash = ?", arguments: [hash]
                    ) else { throw SQLiteClipStoreError.missingCopy }
                    item = try decodeItem(row: row)
                }
                _ = try remove(.overflow(limit: limit), in: db)
                return item
            }
        } catch {
            // A rollback cannot undo the file write. Reuse the same guarded cleanup path,
            // which checks for another connection having acquired the asset in the meantime.
            if let createdImage {
                try? dbQueue.write { db in
                    try db.execute(sql: "INSERT OR IGNORE INTO pending_image_deletes VALUES (?, ?)",
                                   arguments: [hash, createdImage])
                }
            }
            throw error
        }
    }

    public func setPinned(id: String, isPinned: Bool, at date: Date) throws -> ClipItem? {
        try dbQueue.write { db in
            try db.execute(sql: "UPDATE clips SET is_pinned = ?, updated_at = MAX(updated_at, ?) WHERE id = ?",
                           arguments: [isPinned, date.timeIntervalSince1970, id])
            return try Row.fetchOne(db, sql: "SELECT * FROM clips WHERE id = ?", arguments: [id]).map(decodeItem)
        }
    }

    public func recordPaste(id: String, at date: Date) throws -> ClipItem? {
        try dbQueue.write { db in
            let time = date.timeIntervalSince1970
            try db.execute(sql: """
                UPDATE clips SET paste_count = paste_count + 1,
                    last_pasted_at = MAX(COALESCE(last_pasted_at, ?), ?), updated_at = MAX(updated_at, ?)
                WHERE id = ?
                """, arguments: [time, time, time, id])
            return try Row.fetchOne(db, sql: "SELECT * FROM clips WHERE id = ?", arguments: [id]).map(decodeItem)
        }
    }

    @discardableResult
    public func delete(id: String) throws -> Bool {
        try remove(.id(id)) > 0
    }

    public func remove(_ selection: ClipRemoval) throws -> Int {
        try dbQueue.write { db in try remove(selection, in: db) }
    }

    private func remove(_ selection: ClipRemoval, in db: Database) throws -> Int {
        switch selection {
        case .id(let id):
            try db.execute(sql: "DELETE FROM clips WHERE id = ?", arguments: [id])
        case let .clear(cutoff, includePinned):
            let time = cutoff?.timeIntervalSince1970
            try db.execute(sql: """
                DELETE FROM clips WHERE (? OR is_pinned = 0) AND (? IS NULL OR last_copied_at < ?)
                """, arguments: [includePinned, time, time])
        case .overflow(let limit):
            try db.execute(sql: """
                DELETE FROM clips WHERE is_pinned = 0 AND id IN (
                    SELECT id FROM clips WHERE is_pinned = 0
                    ORDER BY last_copied_at DESC, created_at DESC, rowid DESC LIMIT -1 OFFSET ?
                )
                """, arguments: [max(0, limit)])
        }
        return db.changesCount
    }

    public func flushDeletedImages(using files: ClipImageStoring) throws {
        guard try dbQueue.read({ db in
            try Bool.fetchOne(db, sql: "SELECT EXISTS(SELECT 1 FROM pending_image_deletes)") == true
        }) else { return }
        try dbQueue.write { db in
            // Recheck while holding the writer lock. A copy may have reused this path since deletion.
            let rows = try Row.fetchAll(db, sql: """
                SELECT p.rowid, p.content_hash, p.metadata_json, c.metadata_json AS live
                FROM pending_image_deletes p LEFT JOIN clips c ON c.content_hash = p.content_hash
                """)
            for row in rows {
                let hash: String = row["content_hash"]
                let json: String = row["metadata_json"]
                let live: String? = row["live"]
                guard let metadata = try? ImageClipMetadata(jsonString: json),
                      metadata.relativePath.hasPrefix("Images/\(hash).") else { continue }
                let reused: Bool
                if let live {
                    guard let current = try? ImageClipMetadata(jsonString: live) else { continue }
                    reused = current.relativePath == metadata.relativePath
                } else {
                    reused = false
                }
                if !reused {
                    do { try files.deleteImage(relativePath: metadata.relativePath) }
                    catch { continue }
                }
                let rowID: Int64 = row["rowid"]
                try db.execute(sql: "DELETE FROM pending_image_deletes WHERE rowid = ?", arguments: [rowID])
            }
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
    case missingCopy
}
