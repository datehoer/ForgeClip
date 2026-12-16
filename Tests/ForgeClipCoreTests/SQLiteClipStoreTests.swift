import Foundation
import GRDB
import Testing
@testable import ForgeClipCore

struct SQLiteClipStoreTests {
    @Test func migrationCreatesClipsTable() throws {
        let dbQueue = try DatabaseQueue()

        try ForgeClipDatabase.migrate(dbQueue)

        let tableExists = try dbQueue.read { db in
            try Bool.fetchOne(
                db,
                sql: "SELECT EXISTS(SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'clips')"
            ) ?? false
        }
        #expect(tableExists)
    }

    @Test func sqliteStorePersistsClipAcrossReopen() throws {
        let path = try temporaryDatabasePath()
        let now = Date(timeIntervalSince1970: 100)
        let item = ClipItem(
            id: "clip_test",
            content: "{\"error\":\"timeout\"}",
            contentHash: "hash_test",
            contentType: .json,
            sourceAppName: "Terminal",
            sourceBundleID: "com.apple.Terminal",
            createdAt: now,
            updatedAt: now,
            lastCopiedAt: now,
            copyCount: 2,
            isPinned: true,
            tags: ["debug"]
        )

        try SQLiteClipStore(path: path).save(item)
        let reopened = try SQLiteClipStore(path: path)

        let byID = try reopened.item(id: "clip_test")
        let byHash = try reopened.item(contentHash: "hash_test")

        #expect(byID == item)
        #expect(byHash?.id == "clip_test")
    }

    @Test func sqliteStoreDeletesClipAcrossReopen() throws {
        let path = try temporaryDatabasePath()
        let now = Date(timeIntervalSince1970: 100)
        let item = ClipItem(
            id: "clip_delete",
            content: "delete me",
            contentHash: "hash_delete",
            contentType: .text,
            createdAt: now,
            updatedAt: now,
            lastCopiedAt: now
        )
        let store = try SQLiteClipStore(path: path)
        try store.save(item)

        #expect(try store.delete(id: item.id))

        let reopened = try SQLiteClipStore(path: path)
        #expect(try reopened.item(id: item.id) == nil)
        #expect(try reopened.delete(id: item.id) == false)
    }

    @Test func clipServiceDeduplicatesWithSQLiteStore() throws {
        let path = try temporaryDatabasePath()
        let service = try ClipService(
            store: SQLiteClipStore(path: path),
            processor: ClipProcessor()
        )

        _ = try service.record(content: "same content", now: Date(timeIntervalSince1970: 100))
        _ = try service.record(content: "same content", now: Date(timeIntervalSince1970: 200))

        let reopened = try ClipService(
            store: SQLiteClipStore(path: path),
            processor: ClipProcessor()
        )
        let clips = try reopened.recent(limit: 10)

        #expect(clips.count == 1)
        #expect(clips[0].copyCount == 2)
        #expect(clips[0].lastCopiedAt == Date(timeIntervalSince1970: 200))
    }

    @Test func cleanupQueriesOnlyOldestUnpinnedRows() throws {
        let store = try SQLiteClipStore(path: temporaryDatabasePath())
        let service = ClipService(store: store, processor: ClipProcessor())
        let pinned = try service.record(content: "pinned note", now: Date(timeIntervalSince1970: 100)).acceptedItem!
        let older = try service.record(content: "older note", now: Date(timeIntervalSince1970: 200)).acceptedItem!
        let newer = try service.record(content: "newer note", now: Date(timeIntervalSince1970: 300)).acceptedItem!
        _ = try service.setPinned(id: pinned.id, isPinned: true)

        #expect(try store.unpinnedItemCount() == 2)
        #expect(try store.oldestUnpinnedItems(limit: 1).map(\.id) == [older.id])
        #expect(try service.cleanup(maxHistoryCount: 1) == 1)
        #expect(try service.recent(limit: 10).map(\.id) == [pinned.id, newer.id])
    }

    @Test func sqliteStoreReturnsPagedRecentClipsInHistoryOrder() throws {
        let path = try temporaryDatabasePath()
        let service = try ClipService(
            store: SQLiteClipStore(path: path),
            processor: ClipProcessor()
        )
        for index in 0..<5 {
            _ = try service.record(
                content: "sqlite page clip \(index)",
                now: Date(timeIntervalSince1970: Double(index))
            )
        }

        let page = try service.recent(limit: 2, offset: 2)

        #expect(page.map(\.content) == ["sqlite page clip 2", "sqlite page clip 1"])
    }

    @Test func sqliteStoreCountsAllAndSearchMatches() throws {
        let path = try temporaryDatabasePath()
        let service = try ClipService(
            store: SQLiteClipStore(path: path),
            processor: ClipProcessor()
        )

        _ = try service.record(content: "sqlite count swift", sourceAppName: "Terminal")
        _ = try service.record(content: "sqlite count release", sourceAppName: "Notes")
        _ = try service.record(content: "{\"count\":true}", sourceAppName: "Editor")

        #expect(try service.count() == 3)
        #expect(try service.count(query: "count") == 3)
        #expect(try service.count(query: "terminal") == 1)
        #expect(try service.count(query: "json") == 1)
    }

    @Test func sqliteStoreReturnsPagedSearchClipsInHistoryOrder() throws {
        let path = try temporaryDatabasePath()
        let service = try ClipService(
            store: SQLiteClipStore(path: path),
            processor: ClipProcessor()
        )
        for index in 0..<5 {
            _ = try service.record(
                content: "sqlite search clip \(index)",
                now: Date(timeIntervalSince1970: Double(index))
            )
        }

        let page = try service.search(query: "search", limit: 2, offset: 2)

        #expect(page.map(\.content) == ["sqlite search clip 2", "sqlite search clip 1"])
    }

    private func temporaryDatabasePath() throws -> String {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ForgeClipTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("forgeclip.sqlite").path
    }
}
