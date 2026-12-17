import Foundation
import GRDB
import Testing
@testable import ForgeClipCore

struct StorageSafetyTests {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private var path: String { root.appendingPathComponent("test.sqlite").path }
    private let image = ClipboardImageContent(data: Data([1, 2, 3]), pasteboardType: "public.png", fileExtension: "png")

    @Test func upgradePreservesLegacyRowsAndPins() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let db = try ClipStorage(path: path)
        let row = try #require(try db.service().record(image: image).acceptedItem)
        try db.service().setPinned(id: row.id, isPinned: true)
        // Reconstruct the schema immediately before the new migration, retaining a real clip and file.
        let legacy = try DatabaseQueue(path: path)
        try legacy.write { db in
            try db.execute(sql: """
                DROP TRIGGER enqueue_image_delete;
                DROP TABLE pending_image_deletes;
                DELETE FROM grdb_migrations WHERE identifier = 'pendingImageDeletes';
                """)
        }
        let upgraded = try ClipStorage(path: path)
        let service = upgraded.service()
        #expect(try service.get(id: row.id)?.isPinned == true)
        #expect(try service.clear() == 0)
        let relative = "Images/\(row.contentHash).png"
        #expect(try upgraded.files.imageData(relativePath: relative) == image.data)
        #expect(try service.clear(includePinned: true) == 1)
        #expect(try upgraded.files.imageData(relativePath: relative) == nil)
    }

    @Test func deletesRejectUnmanagedPathsAndLinkedDirectories() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let assets = root.appendingPathComponent("Assets")
        let files = try FileClipImageStore(rootDirectory: assets)
        let export = root.appendingPathComponent("export.png")
        try image.data.write(to: export)
        for unsafe in ["../export.png", "Images/../export.png", "export.png", "Images", "/export.png"] {
            #expect(throws: ClipImageStoreError.self) { try files.deleteImage(relativePath: unsafe) }
        }
        let directory = assets.appendingPathComponent("Images")
        try FileManager.default.removeItem(at: directory)
        try FileManager.default.createSymbolicLink(at: directory, withDestinationURL: root)
        #expect(throws: ClipImageStoreError.self) { try files.deleteImage(relativePath: "Images/export.png") }
        #expect(try Data(contentsOf: export) == image.data)
    }

    @Test func invalidArgumentsNeverOpenStorage() throws {
        var opens = 0
        let cli = ForgeClipCLI {
            opens += 1
            return try ClipStorage(path: path).service()
        }
        for arguments in [
            ["clear", "--older-then", "30d"], ["clear", "--include-pinned", "--older-then", "30d"],
            ["clear", "--limit", "1"], ["clear", "30d"], ["clear", "--older-than"],
            ["clear", "--older-than", "30d", "--older-than", "1d"], ["clear", "--older-than", "0d"],
            ["clear", "--older-than", "-1m"], ["clear", "--older-than", "30s"],
            ["clear", "--include-pinned", "--include-pinned"], ["clear", "--json", "--json"],
            ["delete", "id", "extra"], ["delete", "id", "--include-pinned"], ["pin", "id", "--limit", "3"],
            ["unpin"], ["recent", "--limit", "0"], ["search", "--limit", "-5", "fixture"],
            ["recent", "unexpected"], ["get", "id", "--raw", "--json"], ["search", "--unknown"],
        ] {
            let result = cli.run(arguments: arguments)
            #expect(result.exitCode != 0)
            #expect(result.stdout.isEmpty)
        }
        #expect(opens == 0)
        #expect(!FileManager.default.fileExists(atPath: root.path))
    }

    @Test func cliRemovesOnlyEligibleManagedFiles() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let db = try ClipStorage(path: path)
        let service = db.service()
        let cli = ForgeClipCLI { try ClipStorage(path: path).service() }
        let old = Date(timeIntervalSinceNow: -3600 * 48)
        let a = try #require(try service.record(image: image, now: old).acceptedItem)
        let another = ClipboardImageContent(data: Data([4]), pasteboardType: "public.png", fileExtension: "png")
        let b = try #require(try service.record(image: another, now: old).acceptedItem)
        try service.setPinned(id: b.id, isPinned: true)
        try service.record(content: "new fixture")
        let exported = root.appendingPathComponent("export.png")
        try image.data.write(to: exported)
        func exists(_ item: ClipItem) -> Bool {
            FileManager.default.fileExists(atPath: db.files.absoluteURL(for: "Images/\(item.contentHash).png").path)
        }
        #expect(cli.run(arguments: ["clear", "--older-then", "1d", "--include-pinned"]).exitCode != 0)
        #expect(try service.count() == 3)
        #expect(exists(a) && exists(b))
        #expect(cli.run(arguments: ["clear", "--older-than", "24h", "--json"]).stdout == "{\"deleted_count\":1}\n")
        #expect(try service.count() == 2)
        #expect(!exists(a) && exists(b))
        #expect(cli.run(arguments: ["delete", b.id]).exitCode == 0)
        #expect(!exists(b))
        #expect(try service.count() == 1)
        #expect(try Data(contentsOf: exported) == image.data)
    }

    @Test func failedFileRemovalIsRetriedAndReusedImageSurvives() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let db = try ClipStorage(path: path)
        let service = db.service()
        let failed = ClipService(store: db.store, processor: ClipProcessor(), imageStore: FailingDeletes())
        let row = try #require(try service.record(image: image).acceptedItem)
        let relative = "Images/\(row.contentHash).png"
        #expect(try failed.delete(id: row.id))
        #expect(try service.get(id: row.id) == nil)
        #expect(try db.files.imageData(relativePath: relative) == image.data)
        _ = try service.record(image: image)
        #expect(try db.files.imageData(relativePath: relative) == image.data)
        #expect(try failed.clear() == 1)
        _ = try ClipStorage(path: path)
        #expect(try db.files.imageData(relativePath: relative) == nil)
    }

    @Test func automaticCleanupKeepsPinnedFilesAndRemovesOverflow() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let db = try ClipStorage(path: path)
        let first = db.service(limit: 1)
        let second = try ClipStorage(path: path).service()
        let a = try #require(try first.record(image: image).acceptedItem)
        _ = try second.setPinned(id: a.id, isPinned: true)
        try first.record(content: "synthetic text")
        #expect(try first.get(id: a.id)?.isPinned == true)
        #expect(try db.files.imageData(relativePath: "Images/\(a.contentHash).png") != nil)
        _ = try second.setPinned(id: a.id, isPinned: false)
        #expect(try first.cleanup() == 1)
        #expect(try db.files.imageData(relativePath: "Images/\(a.contentHash).png") == nil)
    }

    @Test func concurrentCopiesPastesAndPinPreserveEveryUpdate() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let first = try ClipStorage(path: path).service()
        let item = try #require(try first.record(content: "shared fixture").acceptedItem)
        let path = self.path
        try await withThrowingTaskGroup(of: Void.self) { group in
            for i in 0..<2 {
                group.addTask {
                    let service = try ClipStorage(path: path).service()
                    for index in 0..<25 {
                        try service.record(content: "shared fixture")
                        try service.recordPaste(id: item.id)
                        if i == 0 && index == 2 { try service.setPinned(id: item.id, isPinned: true) }
                    }
                }
            }
            try await group.waitForAll()
        }
        let saved = try #require(try first.get(id: item.id))
        #expect(saved.copyCount == 51)
        #expect(saved.pasteCount == 50)
        #expect(saved.isPinned)
        #expect(try first.cleanup(maxHistoryCount: 0) == 0)
        #expect(try ClipStorage(path: path).service().delete(id: item.id))
        #expect(try first.recordPaste(id: item.id) == nil)
        #expect(try first.setPinned(id: item.id, isPinned: false) == nil)
        #expect(try first.count() == 0)
    }

    @Test func rolledBackImageInsertLeavesNoManagedFile() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = try ClipStorage(path: path)
        let queue = try DatabaseQueue(path: path)
        try queue.write { db in
            try db.execute(sql: """
                CREATE TRIGGER fail_image BEFORE INSERT ON clips
                BEGIN SELECT RAISE(ABORT, 'fixture'); END
                """)
        }
        let service = storage.service()
        #expect(throws: DatabaseError.self) { try service.record(image: image) }
        #expect(try service.count() == 0)
        let files = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Assets/Images").path)
        #expect(files.isEmpty)
    }

    @Test func cleanupFailureRollsBackCopyCounter() throws {
        let queue = try DatabaseQueue()
        let db = try SQLiteClipStore(dbQueue: queue)
        let service = ClipService(store: db, processor: ClipProcessor())
        try service.record(content: "first fixture")
        let row = try #require(try service.record(content: "second fixture").acceptedItem)
        try queue.write { db in
            try db.execute(sql: """
                CREATE TRIGGER fail_cleanup BEFORE DELETE ON clips
                BEGIN SELECT RAISE(ABORT, 'fixture'); END
                """)
        }
        let limited = ClipService(store: db, processor: ClipProcessor(), maxHistoryCount: 1)
        #expect(throws: DatabaseError.self) { try limited.record(content: "second fixture") }
        #expect(try service.get(id: row.id)?.copyCount == 1)
        #expect(try service.count() == 2)
        try queue.write { try $0.execute(sql: "DROP TRIGGER fail_cleanup") }
        try limited.record(content: "second fixture")
        #expect(try service.get(id: row.id)?.copyCount == 2)
        #expect(try service.count() == 1)
    }
}

private struct FailingDeletes: ClipImageStoring {
    func saveImage(data: Data, contentHash: String, fileExtension: String) throws -> StoredImageAsset {
        throw CocoaError(.fileWriteUnknown)
    }
    func imageData(relativePath: String) throws -> Data? { nil }
    func deleteImage(relativePath: String) throws { throw CocoaError(.fileWriteNoPermission) }
    func absoluteURL(for relativePath: String) -> URL { URL(fileURLWithPath: "/") }
}
