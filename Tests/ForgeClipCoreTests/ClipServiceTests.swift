import Foundation
import Testing
@testable import ForgeClipCore

struct ClipServiceTests {
    @Test func recordingDuplicateContentUpdatesExistingClip() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())

        _ = try service.record(content: "same content", now: Date(timeIntervalSince1970: 100))
        _ = try service.record(content: "same content", now: Date(timeIntervalSince1970: 200))

        let clips = try service.recent(limit: 10)
        #expect(clips.count == 1)
        #expect(clips[0].copyCount == 2)
        #expect(clips[0].lastCopiedAt == Date(timeIntervalSince1970: 200))
    }

    @Test func recentSupportsOffsetPagination() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        for index in 0..<5 {
            _ = try service.record(
                content: "page clip \(index)",
                now: Date(timeIntervalSince1970: Double(index))
            )
        }

        let firstPage = try service.recent(limit: 2, offset: 0)
        let secondPage = try service.recent(limit: 2, offset: 2)

        #expect(firstPage.map(\.content) == ["page clip 4", "page clip 3"])
        #expect(secondPage.map(\.content) == ["page clip 2", "page clip 1"])
    }

    @Test func countReportsTotalAndSearchMatchCounts() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())

        _ = try service.record(content: "swift build", sourceAppName: "Terminal")
        _ = try service.record(content: "release notes", sourceAppName: "Notes")
        _ = try service.record(content: "{\"status\":\"ok\"}", sourceAppName: "Editor")

        #expect(try service.count() == 3)
        #expect(try service.count(query: "swift") == 1)
        #expect(try service.count(query: "json") == 1)
        #expect(try service.count(query: "terminal") == 1)
        #expect(try service.count(query: " ") == 3)
    }

    @Test func searchMatchesContentTypeAndSourceAppCaseInsensitively() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())

        _ = try service.record(content: "{\"error\":\"timeout\"}", sourceAppName: "Terminal")
        _ = try service.record(content: "plain note", sourceAppName: "Notes")

        #expect(try service.search(query: "ERROR", limit: 10).count == 1)
        #expect(try service.search(query: "json", limit: 10).count == 1)
        #expect(try service.search(query: "terminal", limit: 10).count == 1)
    }

    @Test func searchSupportsOffsetPagination() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        for index in 0..<5 {
            _ = try service.record(
                content: "search page clip \(index)",
                now: Date(timeIntervalSince1970: Double(index))
            )
        }

        let secondPage = try service.search(query: "page", limit: 2, offset: 2)

        #expect(secondPage.map(\.content) == ["search page clip 2", "search page clip 1"])
    }

    @Test func pinnedClipsSortBeforeUnpinnedClips() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())

        let older = try service.record(content: "older", now: Date(timeIntervalSince1970: 100)).acceptedItem!
        _ = try service.record(content: "newer", now: Date(timeIntervalSince1970: 200))
        _ = try service.setPinned(id: older.id, isPinned: true)

        let clips = try service.recent(limit: 10)
        #expect(clips.first?.id == older.id)
        #expect(clips.first?.isPinned == true)
    }

    @Test func recordPasteUpdatesPasteMetadata() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let item = try service.record(
            content: "paste target",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!

        let updated = try service.recordPaste(
            id: item.id,
            now: Date(timeIntervalSince1970: 200)
        )

        #expect(updated?.id == item.id)
        #expect(updated?.pasteCount == 1)
        #expect(updated?.lastPastedAt == Date(timeIntervalSince1970: 200))
        #expect(updated?.updatedAt == Date(timeIntervalSince1970: 200))
    }

    @Test func automaticCleanupDeletesOldestUnpinnedClipsBeyondLimit() throws {
        let service = ClipService(
            store: InMemoryClipStore(),
            processor: ClipProcessor(),
            maxHistoryCount: 2
        )

        _ = try service.record(content: "oldest", now: Date(timeIntervalSince1970: 100))
        _ = try service.record(content: "middle", now: Date(timeIntervalSince1970: 200))
        _ = try service.record(content: "newest", now: Date(timeIntervalSince1970: 300))

        #expect(try service.recent(limit: 10).map(\.content) == ["newest", "middle"])
        #expect(try service.search(query: "oldest", limit: 10).isEmpty)
    }

    @Test func automaticCleanupPreservesPinnedClipsBeyondLimit() throws {
        let service = ClipService(
            store: InMemoryClipStore(),
            processor: ClipProcessor(),
            maxHistoryCount: 1
        )
        let pinned = try service.record(content: "pinned old", now: Date(timeIntervalSince1970: 100)).acceptedItem!
        _ = try service.setPinned(id: pinned.id, isPinned: true)

        _ = try service.record(content: "regular middle", now: Date(timeIntervalSince1970: 200))
        _ = try service.record(content: "regular newest", now: Date(timeIntervalSince1970: 300))

        let clips = try service.recent(limit: 10)
        #expect(clips.map(\.content) == ["pinned old", "regular newest"])
        #expect(clips.first?.isPinned == true)
    }

    @Test func changedSettingsAffectNextRecordedClip() throws {
        var currentSettings = ForgeClipSettings.defaults
        let service = ClipService(
            store: InMemoryClipStore(),
            processor: ClipProcessor(),
            settingsProvider: { currentSettings }
        )
        _ = try service.record(content: "first note", now: Date(timeIntervalSince1970: 100))

        currentSettings.maxContentLength = 4
        #expect(try service.record(content: "long note").acceptedItem == nil)
        currentSettings.maxContentLength = 100
        currentSettings.maxHistoryCount = 1
        _ = try service.record(content: "new note", now: Date(timeIntervalSince1970: 200))

        #expect(try service.recent(limit: 10).map(\.content) == ["new note"])
    }

    @Test func deleteRemovesClipByID() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let item = try service.record(content: "delete target", now: Date(timeIntervalSince1970: 100)).acceptedItem!

        let deleted = try service.delete(id: item.id)

        #expect(deleted)
        #expect(try service.get(id: item.id) == nil)
        #expect(try service.delete(id: item.id) == false)
    }

    @Test func clearRemovesUnpinnedByDefaultAndCanIncludePinned() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let pinned = try service.record(content: "pinned keep", now: Date(timeIntervalSince1970: 100)).acceptedItem!
        _ = try service.setPinned(id: pinned.id, isPinned: true)
        _ = try service.record(content: "regular delete", now: Date(timeIntervalSince1970: 200))

        let unpinnedDeleted = try service.clear(includePinned: false)

        #expect(unpinnedDeleted == 1)
        #expect(try service.recent(limit: 10).map(\.content) == ["pinned keep"])

        let pinnedDeleted = try service.clear(includePinned: true)

        #expect(pinnedDeleted == 1)
        #expect(try service.recent(limit: 10).isEmpty)
    }

    @Test func clearOlderThanUsesLastCopiedAtAndKeepsPinnedByDefault() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let pinned = try service.record(content: "old pinned", now: Date(timeIntervalSince1970: 100)).acceptedItem!
        _ = try service.setPinned(id: pinned.id, isPinned: true)
        _ = try service.record(content: "old regular", now: Date(timeIntervalSince1970: 150))
        _ = try service.record(content: "new regular", now: Date(timeIntervalSince1970: 300))

        let deleted = try service.clear(
            olderThan: Date(timeIntervalSince1970: 200),
            includePinned: false
        )

        #expect(deleted == 1)
        #expect(try service.recent(limit: 10).map(\.content) == ["old pinned", "new regular"])
    }

    @Test func recordingImageStoresMetadataAndDeduplicatesByImageBytes() throws {
        let imageStore = FakeImageStore()
        let service = ClipService(
            store: InMemoryClipStore(),
            processor: ClipProcessor(),
            imageStore: imageStore
        )
        let image = ClipboardImageContent(
            data: Data([1, 2, 3, 4]),
            pasteboardType: "public.png",
            fileExtension: "png",
            width: 2,
            height: 2
        )

        let first = try service.record(
            image: image,
            sourceAppName: "Preview",
            sourceBundleID: "com.apple.Preview",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        _ = try service.record(
            image: image,
            sourceAppName: "Preview",
            sourceBundleID: "com.apple.Preview",
            now: Date(timeIntervalSince1970: 200)
        )

        let clips = try service.recent(limit: 10)
        let metadata = try ImageClipMetadata(jsonString: first.metadataJSON ?? "")

        #expect(clips.count == 1)
        #expect(clips[0].contentType == .image)
        #expect(clips[0].copyCount == 2)
        #expect(clips[0].lastCopiedAt == Date(timeIntervalSince1970: 200))
        #expect(clips[0].content.contains("Image"))
        #expect(metadata.relativePath == "Images/\(first.contentHash).png")
        #expect(metadata.byteCount == 4)
        #expect(metadata.width == 2)
        #expect(metadata.height == 2)
        #expect(imageStore.savedImages.count == 1)
    }
}

private final class FakeImageStore: ClipImageStoring {
    private(set) var savedImages: [String: Data] = [:]

    func saveImage(data: Data, contentHash: String, fileExtension: String) throws -> StoredImageAsset {
        let relativePath = "Images/\(contentHash).\(fileExtension)"
        savedImages[relativePath] = data
        return StoredImageAsset(relativePath: relativePath, byteCount: data.count)
    }

    func imageData(relativePath: String) throws -> Data? {
        savedImages[relativePath]
    }

    func deleteImage(relativePath: String) throws {
        savedImages.removeValue(forKey: relativePath)
    }

    func absoluteURL(for relativePath: String) -> URL {
        URL(fileURLWithPath: "/tmp").appendingPathComponent(relativePath)
    }
}
