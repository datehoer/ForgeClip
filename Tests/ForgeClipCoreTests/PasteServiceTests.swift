import Foundation
import Testing
@testable import ForgeClipCore

struct PasteServiceTests {
    @Test func missingClipDoesNotWriteOrTrigger() throws {
        let fixture = PasteFixture()

        let result = try fixture.pasteService.paste(
            id: "missing",
            shouldTriggerPaste: true,
            now: Date(timeIntervalSince1970: 200)
        )

        #expect(result == .missingClip(id: "missing"))
        #expect(fixture.writer.writes.isEmpty)
        #expect(fixture.trigger.triggerCount == 0)
    }

    @Test func writeOnlyPasteWritesContentAndUpdatesMetadata() throws {
        let fixture = PasteFixture()
        let item = try fixture.clipService.record(
            content: "plain paste text",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!

        let result = try fixture.pasteService.paste(
            id: item.id,
            shouldTriggerPaste: false,
            now: Date(timeIntervalSince1970: 200)
        )

        guard case let .pasted(updated) = result else {
            Issue.record("Expected pasted result, got \(result)")
            return
        }
        #expect(fixture.writer.writes == [PasteWrite(content: "plain paste text", mode: .normal)])
        #expect(fixture.trigger.triggerCount == 0)
        #expect(updated.pasteCount == 1)
        #expect(updated.lastPastedAt == Date(timeIntervalSince1970: 200))
    }

    @Test func triggeredPasteWritesContentUpdatesMetadataAndTriggersOnce() throws {
        let fixture = PasteFixture()
        let item = try fixture.clipService.record(
            content: "swift test",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!

        let result = try fixture.pasteService.paste(
            id: item.id,
            shouldTriggerPaste: true,
            now: Date(timeIntervalSince1970: 200)
        )

        guard case let .pasted(updated) = result else {
            Issue.record("Expected pasted result, got \(result)")
            return
        }
        #expect(fixture.writer.writes == [PasteWrite(content: "swift test", mode: .normal)])
        #expect(fixture.trigger.triggerCount == 1)
        #expect(updated.pasteCount == 1)
    }

    @Test func plainTextModeIsPreservedForPasteboardWriter() throws {
        let fixture = PasteFixture()
        let item = try fixture.clipService.record(
            content: "{\"message\":\"ok\"}",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!

        _ = try fixture.pasteService.paste(
            id: item.id,
            mode: .plainText,
            shouldTriggerPaste: false,
            now: Date(timeIntervalSince1970: 200)
        )

        #expect(fixture.writer.writes == [PasteWrite(content: "{\"message\":\"ok\"}", mode: .plainText)])
    }

    @Test func sqliteBackedPastePersistsMetadataAcrossReopen() throws {
        let path = try temporaryDatabasePath()
        let clipService = try ClipService(
            store: SQLiteClipStore(path: path),
            processor: ClipProcessor()
        )
        let item = try clipService.record(
            content: "persisted paste text",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        let writer = FakePasteboardWriter()
        let trigger = FakePasteTrigger()
        let pasteService = PasteService(
            clipService: clipService,
            pasteboardWriter: writer,
            pasteTrigger: trigger
        )

        _ = try pasteService.paste(
            id: item.id,
            shouldTriggerPaste: false,
            now: Date(timeIntervalSince1970: 200)
        )

        let reopened = try ClipService(
            store: SQLiteClipStore(path: path),
            processor: ClipProcessor()
        )
        let persisted = try reopened.get(id: item.id)

        #expect(persisted?.pasteCount == 1)
        #expect(persisted?.lastPastedAt == Date(timeIntervalSince1970: 200))
    }

    @Test func imagePasteWritesImageDataAndUpdatesMetadata() throws {
        let imageStore = PasteFakeImageStore()
        let clipService = ClipService(
            store: InMemoryClipStore(),
            processor: ClipProcessor(),
            imageStore: imageStore
        )
        let image = ClipboardImageContent(
            data: Data([9, 8, 7]),
            pasteboardType: "public.png",
            fileExtension: "png",
            width: 3,
            height: 1
        )
        let item = try clipService.record(
            image: image,
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        let writer = FakePasteboardWriter()
        let trigger = FakePasteTrigger()
        let pasteService = PasteService(
            clipService: clipService,
            pasteboardWriter: writer,
            pasteTrigger: trigger,
            imageStore: imageStore
        )

        let result = try pasteService.paste(
            id: item.id,
            shouldTriggerPaste: false,
            now: Date(timeIntervalSince1970: 200)
        )

        guard case let .pasted(updated) = result else {
            Issue.record("Expected pasted image result, got \(result)")
            return
        }
        #expect(writer.imageWrites == [ImagePasteWrite(data: image.data, pasteboardType: "public.png")])
        #expect(writer.writes.isEmpty)
        #expect(updated.pasteCount == 1)
        #expect(updated.lastPastedAt == Date(timeIntervalSince1970: 200))
        #expect(trigger.triggerCount == 0)
    }

    private func temporaryDatabasePath() throws -> String {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ForgeClipPasteServiceTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("forgeclip.sqlite").path
    }
}

private final class PasteFixture {
    let clipService: ClipService
    let writer: FakePasteboardWriter
    let trigger: FakePasteTrigger
    let pasteService: PasteService

    init() {
        clipService = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        writer = FakePasteboardWriter()
        trigger = FakePasteTrigger()
        pasteService = PasteService(
            clipService: clipService,
            pasteboardWriter: writer,
            pasteTrigger: trigger
        )
    }
}

private struct PasteWrite: Equatable {
    var content: String
    var mode: PasteMode
}

private struct ImagePasteWrite: Equatable {
    var data: Data
    var pasteboardType: String
}

private final class FakePasteboardWriter: PasteboardWriting {
    private(set) var writes: [PasteWrite] = []
    private(set) var imageWrites: [ImagePasteWrite] = []

    func writeString(_ content: String, mode: PasteMode) throws {
        writes.append(PasteWrite(content: content, mode: mode))
    }

    func writeImage(_ data: Data, pasteboardType: String) throws {
        imageWrites.append(ImagePasteWrite(data: data, pasteboardType: pasteboardType))
    }
}

private final class FakePasteTrigger: PasteTriggering {
    private(set) var triggerCount = 0

    func triggerPaste() throws {
        triggerCount += 1
    }
}

private final class PasteFakeImageStore: ClipImageStoring {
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
