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

        try migrator.migrate(dbQueue)
    }
}
