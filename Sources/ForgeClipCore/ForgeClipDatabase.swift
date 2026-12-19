import Foundation
import GRDB

public enum ForgeClipDatabase {
    public static func defaultApplicationSupportDirectory(
        fileManager: FileManager = .default
    ) throws -> URL {
        let applicationSupport = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = applicationSupport.appendingPathComponent("ForgeClip", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    public static func defaultDatabasePath(fileManager: FileManager = .default) throws -> String {
        let directory = try defaultApplicationSupportDirectory(fileManager: fileManager)
        return directory.appendingPathComponent("forgeclip.sqlite").path
    }

    public static func assetsDirectory(forDatabasePath path: String) -> URL {
        URL(fileURLWithPath: path)
            .deletingLastPathComponent()
            .appendingPathComponent("Assets", isDirectory: true)
    }

    public static func databasePath(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) throws -> String {
        if let override = environment["FORGECLIP_DATABASE_PATH"] {
            let path = override.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !path.isEmpty else { throw CocoaError(.fileReadInvalidFileName) }
            return path
        }
        return try defaultDatabasePath()
    }

    public static func migrate(_ dbQueue: DatabaseQueue) throws {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("createClips") { db in
            try db.create(table: "clips", ifNotExists: true) { table in
                table.column("id", .text).primaryKey()
                table.column("content", .text).notNull()
                table.column("content_hash", .text).notNull().unique()
                table.column("content_type", .text).notNull()
                table.column("source_app", .text)
                table.column("source_bundle_id", .text)
                table.column("created_at", .double).notNull()
                table.column("updated_at", .double).notNull()
                table.column("last_copied_at", .double).notNull()
                table.column("last_pasted_at", .double)
                table.column("copy_count", .integer).notNull()
                table.column("paste_count", .integer).notNull()
                table.column("is_pinned", .boolean).notNull()
                table.column("is_favorite", .boolean).notNull()
                table.column("tags_json", .text).notNull()
                table.column("ai_summary", .text)
                table.column("metadata_json", .text)
            }

            try db.create(index: "idx_clips_content_hash", on: "clips", columns: ["content_hash"], unique: true, ifNotExists: true)
            try db.create(index: "idx_clips_last_copied_at", on: "clips", columns: ["last_copied_at"], ifNotExists: true)
            try db.create(index: "idx_clips_is_pinned", on: "clips", columns: ["is_pinned"], ifNotExists: true)
        }

        migrator.registerMigration("clipHistoryOrderIndex") { db in
            try db.create(
                index: "idx_clips_history_order",
                on: "clips",
                columns: ["is_pinned", "last_copied_at", "created_at"],
                ifNotExists: true
            )
        }

        // Enqueue only managed file metadata in the same transaction as the row deletion.
        migrator.registerMigration("pendingImageDeletes") { db in
            try db.execute(sql: """
                CREATE TABLE pending_image_deletes (
                    content_hash TEXT NOT NULL,
                    metadata_json TEXT NOT NULL,
                    PRIMARY KEY(content_hash, metadata_json)
                );
                CREATE TRIGGER enqueue_image_delete AFTER DELETE ON clips
                WHEN OLD.content_type = 'image' AND OLD.metadata_json IS NOT NULL
                BEGIN
                    INSERT OR IGNORE INTO pending_image_deletes VALUES (OLD.content_hash, OLD.metadata_json);
                END;
                """)
        }

        migrator.registerMigration("quickMenuAndHistoryCounts") { db in
            // Recent copies ignore pins. Counts can be read without paging in clip bodies.
            try db.create(index: "idx_clips_copy_order", on: "clips", columns: ["last_copied_at", "created_at"])
            try db.create(index: "idx_clips_type_pinned", on: "clips", columns: ["content_type", "is_pinned"])
        }

        try migrator.migrate(dbQueue)
    }
}

/// The app, capture archive and CLI share a database and its managed image directory.
public struct ClipStorage {
    public let store: SQLiteClipStore
    public let files: FileClipImageStore

    public init(path: String, busyTimeout: TimeInterval = 0.1) throws {
        store = try SQLiteClipStore(path: path, busyTimeout: busyTimeout)
        files = try FileClipImageStore(rootDirectory: ForgeClipDatabase.assetsDirectory(forDatabasePath: path))
        try? store.flushDeletedImages(using: files)
    }

    public func service(
        limit: Int = ForgeClipSettings.defaultMaxHistoryCount,
        settingsProvider: (() -> ForgeClipSettings)? = nil
    ) -> ClipService {
        ClipService(store: store, processor: ClipProcessor(), imageStore: files,
                    maxHistoryCount: limit, settingsProvider: settingsProvider)
    }
}
