import Foundation
import Testing
@testable import ForgeClipAppSupport
@testable import ForgeClipCore

@MainActor
struct HistoryMenuModelTests {
    @Test func refreshLoadsRecentClipsAsMenuItems() throws {
        let fixture = HistoryMenuFixture()
        _ = try fixture.clipService.record(
            content: "older note",
            sourceAppName: "Notes",
            sourceBundleID: "com.apple.Notes",
            now: Date(timeIntervalSince1970: 100)
        )
        _ = try fixture.clipService.record(
            content: "swift build --product ForgeClipApp",
            sourceAppName: "Terminal",
            sourceBundleID: "com.apple.Terminal",
            now: Date(timeIntervalSince1970: 200)
        )

        fixture.model.refresh()

        #expect(fixture.model.items.map(\.preview) == [
            "swift build --product ForgeClipApp",
            "older note"
        ])
        #expect(fixture.model.items[0].content == "swift build --product ForgeClipApp")
        #expect(fixture.model.items[0].contentTypeLabel == "shell")
        #expect(fixture.model.items[0].sourceLabel == "Terminal")
        #expect(fixture.model.items[0].copyCount == 1)
        #expect(fixture.model.selectedItemID == fixture.model.items[0].id)
        #expect(fixture.model.lastErrorMessage == nil)
    }

    @Test func updateQueryLoadsSearchResults() throws {
        let fixture = HistoryMenuFixture()
        _ = try fixture.clipService.record(content: "release checklist", now: Date(timeIntervalSince1970: 100))
        _ = try fixture.clipService.record(content: "swift test --filter HistoryMenuModelTests", now: Date(timeIntervalSince1970: 200))

        fixture.model.updateQuery("swift")

        #expect(fixture.model.query == "swift")
        #expect(fixture.model.items.map(\.preview) == ["swift test --filter HistoryMenuModelTests"])
    }

    @Test func defaultLimitLoadsMoreThanTenRecentClips() throws {
        let fixture = HistoryMenuFixture()
        for index in 0..<11 {
            _ = try fixture.clipService.record(
                content: "clip \(index)",
                now: Date(timeIntervalSince1970: Double(index))
            )
        }

        fixture.model.refresh()

        #expect(fixture.model.items.count == 11)
        #expect(fixture.model.items.first?.preview == "clip 10")
        #expect(fixture.model.items.last?.preview == "clip 0")
    }

    @Test func refreshLoadsOnlyFirstHistoryPageAndMarksMoreAvailable() throws {
        let fixture = HistoryMenuFixture(limit: 10, pageSize: 3)
        for index in 0..<5 {
            _ = try fixture.clipService.record(
                content: "paged clip \(index)",
                now: Date(timeIntervalSince1970: Double(index))
            )
        }

        fixture.model.refresh()

        #expect(fixture.model.items.map(\.preview) == [
            "paged clip 4",
            "paged clip 3",
            "paged clip 2"
        ])
        #expect(fixture.model.canLoadMore)
    }

    @Test func loadMoreAppendsNextHistoryPage() throws {
        let fixture = HistoryMenuFixture(limit: 10, pageSize: 2)
        for index in 0..<5 {
            _ = try fixture.clipService.record(
                content: "more clip \(index)",
                now: Date(timeIntervalSince1970: Double(index))
            )
        }

        fixture.model.refresh()
        fixture.model.loadMore()

        #expect(fixture.model.items.map(\.preview) == [
            "more clip 4",
            "more clip 3",
            "more clip 2",
            "more clip 1"
        ])
        #expect(fixture.model.canLoadMore)
    }

    @Test func refreshExposesLoadedAndTotalHistoryCounts() throws {
        let fixture = HistoryMenuFixture(limit: 10, pageSize: 2)
        for index in 0..<5 {
            _ = try fixture.clipService.record(
                content: "counted clip \(index)",
                now: Date(timeIntervalSince1970: Double(index))
            )
        }

        fixture.model.refresh()

        #expect(fixture.model.items.count == 2)
        #expect(fixture.model.totalItemCount == 5)
        #expect(fixture.model.canLoadMore)

        fixture.model.loadMore()
        fixture.model.loadMore()

        #expect(fixture.model.items.count == 5)
        #expect(fixture.model.totalItemCount == 5)
        #expect(!fixture.model.canLoadMore)
    }

    @Test func updateQueryResetsPaginationToFirstSearchPage() throws {
        let fixture = HistoryMenuFixture(limit: 10, pageSize: 2)
        for index in 0..<5 {
            _ = try fixture.clipService.record(
                content: "query page clip \(index)",
                now: Date(timeIntervalSince1970: Double(index))
            )
        }
        fixture.model.refresh()
        fixture.model.loadMore()

        fixture.model.updateQuery("query")

        #expect(fixture.model.items.map(\.preview) == [
            "query page clip 4",
            "query page clip 3"
        ])
        #expect(fixture.model.canLoadMore)
    }

    @Test func updateQueryExposesMatchingTotalCount() throws {
        let fixture = HistoryMenuFixture(limit: 10, pageSize: 2)
        for index in 0..<5 {
            _ = try fixture.clipService.record(
                content: "matching count clip \(index)",
                now: Date(timeIntervalSince1970: Double(index))
            )
        }
        _ = try fixture.clipService.record(
            content: "unrelated clip",
            now: Date(timeIntervalSince1970: 100)
        )

        fixture.model.updateQuery("matching")

        #expect(fixture.model.items.count == 2)
        #expect(fixture.model.totalItemCount == 5)
        #expect(fixture.model.canLoadMore)
    }

    @Test func pasteDelegatesToPasteServiceAndRefreshesPasteCounts() throws {
        let fixture = HistoryMenuFixture()
        let item = try fixture.clipService.record(
            content: "menu paste sample",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        fixture.model.refresh()

        let result = fixture.model.paste(
            id: item.id,
            mode: .plainText,
            shouldTriggerPaste: false,
            now: Date(timeIntervalSince1970: 200)
        )

        guard case let .pasted(updated)? = result else {
            Issue.record("Expected pasted result, got \(String(describing: result))")
            return
        }
        #expect(updated.pasteCount == 1)
        #expect(fixture.writer.writes == [HistoryPasteWrite(content: "menu paste sample", mode: .plainText)])
        #expect(fixture.trigger.triggerCount == 0)
        #expect(fixture.model.items.first?.pasteCount == 1)
        #expect(fixture.model.lastErrorMessage == nil)
    }

    @Test func previewCollapsesWhitespaceAndTruncatesLongContent() throws {
        let fixture = HistoryMenuFixture(limit: 10)
        let longContent = "line one\n\nline two " + String(repeating: "a", count: 160)
        _ = try fixture.clipService.record(content: longContent, now: Date(timeIntervalSince1970: 100))

        fixture.model.refresh()

        #expect(fixture.model.items.first?.preview.hasPrefix("line one line two") == true)
        #expect(fixture.model.items.first?.preview.hasSuffix("...") == true)
        #expect(fixture.model.items.first?.preview.count == 140)
    }

    @Test func pinningOlderItemRefreshesPinnedStateAndSortsFirst() throws {
        let fixture = HistoryMenuFixture()
        let older = try fixture.clipService.record(
            content: "older command",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        _ = try fixture.clipService.record(
            content: "newer command",
            now: Date(timeIntervalSince1970: 200)
        )
        fixture.model.refresh()

        let updated = fixture.model.setPinned(id: older.id, isPinned: true)

        #expect(updated?.id == older.id)
        #expect(updated?.isPinned == true)
        #expect(fixture.model.items.first?.id == older.id)
        #expect(fixture.model.items.first?.isPinned == true)
        #expect(fixture.model.lastErrorMessage == nil)
    }

    @Test func unpinningPinnedItemRefreshesPinnedState() throws {
        let fixture = HistoryMenuFixture()
        let item = try fixture.clipService.record(
            content: "pin toggle sample",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!

        _ = fixture.model.setPinned(id: item.id, isPinned: true)
        let updated = fixture.model.setPinned(id: item.id, isPinned: false)

        #expect(updated?.isPinned == false)
        #expect(fixture.model.items.first?.id == item.id)
        #expect(fixture.model.items.first?.isPinned == false)
    }

    @Test func pinningMissingItemReturnsNilWithoutContentBearingError() throws {
        let fixture = HistoryMenuFixture()

        let updated = fixture.model.setPinned(id: "clip_missing", isPinned: true)

        #expect(updated == nil)
        #expect(fixture.model.lastErrorMessage == nil)
    }

    @Test func updateQuerySelectsFirstVisibleMatchWhenPreviousSelectionDisappears() throws {
        let fixture = HistoryMenuFixture()
        let first = try fixture.clipService.record(content: "release checklist", now: Date(timeIntervalSince1970: 100)).acceptedItem!
        let second = try fixture.clipService.record(content: "swift test command", now: Date(timeIntervalSince1970: 200)).acceptedItem!
        fixture.model.refresh()
        fixture.model.select(id: first.id)

        fixture.model.updateQuery("swift")

        #expect(fixture.model.items.map(\.id) == [second.id])
        #expect(fixture.model.selectedItemID == second.id)
    }

    @Test func moveSelectionClampsAtListBoundaries() throws {
        let fixture = HistoryMenuFixture()
        let older = try fixture.clipService.record(content: "older", now: Date(timeIntervalSince1970: 100)).acceptedItem!
        let newer = try fixture.clipService.record(content: "newer", now: Date(timeIntervalSince1970: 200)).acceptedItem!
        fixture.model.refresh()

        #expect(fixture.model.selectedItemID == newer.id)
        fixture.model.moveSelection(.next)
        #expect(fixture.model.selectedItemID == older.id)
        fixture.model.moveSelection(.next)
        #expect(fixture.model.selectedItemID == older.id)
        fixture.model.moveSelection(.previous)
        #expect(fixture.model.selectedItemID == newer.id)
        fixture.model.moveSelection(.previous)
        #expect(fixture.model.selectedItemID == newer.id)
    }

    @Test func pasteSelectedDelegatesToPasteService() throws {
        let fixture = HistoryMenuFixture()
        let item = try fixture.clipService.record(
            content: "selected paste sample",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        fixture.model.refresh()
        fixture.model.select(id: item.id)

        let result = fixture.model.pasteSelected(
            mode: .plainText,
            shouldTriggerPaste: false,
            now: Date(timeIntervalSince1970: 200)
        )

        guard case let .pasted(updated)? = result else {
            Issue.record("Expected selected pasted result, got \(String(describing: result))")
            return
        }
        #expect(updated.pasteCount == 1)
        #expect(fixture.writer.writes == [HistoryPasteWrite(content: "selected paste sample", mode: .plainText)])
        #expect(fixture.model.items.first?.pasteCount == 1)
    }

    @Test func togglePinnedSelectedUpdatesPinnedStateAndKeepsSelection() throws {
        let fixture = HistoryMenuFixture()
        let item = try fixture.clipService.record(
            content: "selected pin sample",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        fixture.model.refresh()
        fixture.model.select(id: item.id)

        let pinned = fixture.model.togglePinnedSelected()

        #expect(pinned?.id == item.id)
        #expect(pinned?.isPinned == true)
        #expect(fixture.model.selectedItemID == item.id)
        #expect(fixture.model.items.first?.isPinned == true)
    }

    @Test func clearAllHistoryDeletesPinnedAndUnpinnedItemsAndClearsSelection() throws {
        let fixture = HistoryMenuFixture()
        let pinned = try fixture.clipService.record(
            content: "pinned clear sample",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        _ = fixture.model.setPinned(id: pinned.id, isPinned: true)
        _ = try fixture.clipService.record(
            content: "regular clear sample",
            now: Date(timeIntervalSince1970: 200)
        )
        fixture.model.refresh()

        let deletedCount = fixture.model.clearAllHistory()

        #expect(deletedCount == 2)
        #expect(fixture.model.items.isEmpty)
        #expect(fixture.model.selectedItemID == nil)
        #expect(fixture.model.lastErrorMessage == nil)
        #expect(try fixture.clipService.recent(limit: 10).isEmpty)
    }

    @Test func deleteRemovesOnlySelectedRecordAndReconcilesSelection() throws {
        let fixture = HistoryMenuFixture()
        let older = try fixture.clipService.record(
            content: "older deletion sample",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        let newer = try fixture.clipService.record(
            content: "newer deletion sample",
            now: Date(timeIntervalSince1970: 200)
        ).acceptedItem!
        fixture.model.refresh()
        fixture.model.select(id: newer.id)

        #expect(fixture.model.delete(id: newer.id))
        #expect(fixture.model.items.map(\.id) == [older.id])
        #expect(fixture.model.selectedItemID == older.id)
        #expect(try fixture.clipService.get(id: newer.id) == nil)
    }

    @Test func historyItemsExposeImageMetadataForUIPreview() throws {
        let imageStore = HistoryFakeImageStore()
        let fixture = HistoryMenuFixture(imageStore: imageStore)
        let image = ClipboardImageContent(
            data: Data([1, 2, 3, 4]),
            pasteboardType: "public.png",
            fileExtension: "png",
            width: 2,
            height: 2
        )
        let item = try fixture.clipService.record(
            image: image,
            sourceAppName: "Preview",
            sourceBundleID: "com.apple.Preview",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!

        fixture.model.refresh()

        #expect(fixture.model.items.count == 1)
        #expect(fixture.model.items[0].id == item.id)
        #expect(fixture.model.items[0].contentTypeLabel == "image")
        #expect(fixture.model.items[0].sourceLabel == "Preview")
        #expect(fixture.model.items[0].preview == "Image - PNG - 2x2 - 4 bytes")
        #expect(fixture.model.items[0].metadataJSON == item.metadataJSON)
    }
}

@MainActor
private final class HistoryMenuFixture {
    let clipService: ClipService
    let writer: HistoryFakePasteboardWriter
    let trigger: HistoryFakePasteTrigger
    let model: HistoryMenuModel

    init(limit: Int? = nil, pageSize: Int = 50, imageStore: ClipImageStoring? = nil) {
        clipService = ClipService(
            store: InMemoryClipStore(),
            processor: ClipProcessor(),
            imageStore: imageStore
        )
        writer = HistoryFakePasteboardWriter()
        trigger = HistoryFakePasteTrigger()
        let pasteService = PasteService(
            clipService: clipService,
            pasteboardWriter: writer,
            pasteTrigger: trigger,
            imageStore: imageStore
        )
        if let limit {
            model = HistoryMenuModel(
                clipService: clipService,
                pasteService: pasteService,
                limit: limit,
                pageSize: pageSize
            )
        } else {
            model = HistoryMenuModel(
                clipService: clipService,
                pasteService: pasteService,
                pageSize: pageSize
            )
        }
    }
}

private struct HistoryPasteWrite: Equatable {
    var content: String
    var mode: PasteMode
}

private final class HistoryFakePasteboardWriter: PasteboardWriting {
    private(set) var writes: [HistoryPasteWrite] = []

    func writeString(_ content: String, mode: PasteMode) throws {
        writes.append(HistoryPasteWrite(content: content, mode: mode))
    }
}

private final class HistoryFakePasteTrigger: PasteTriggering {
    private(set) var triggerCount = 0

    func triggerPaste() throws {
        triggerCount += 1
    }
}

private final class HistoryFakeImageStore: ClipImageStoring {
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

extension HistoryMenuModelTests {
    @Test func liveSettingsControlPasteSourceAndHistoryLimit() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let path = dir.appendingPathComponent("history.sqlite").path
        let writer = HistoryFakePasteboardWriter()
        let trigger = HistoryFakePasteTrigger()
        let services = try ForgeClipAppBootstrap.makeAppServices(
            databasePath: path, settingsPath: dir.appendingPathComponent("settings.json").path,
            pasteboardWriter: writer, pasteTrigger: trigger)
        let service = try ClipStorage(path: path).service()
        for i in 0..<6 {
            let clip = try #require(service.record(content: "test row \(i)", now: Date(timeIntervalSince1970: Double(i))).acceptedItem)
            if i < 2 { try service.setPinned(id: clip.id, isPinned: true) }
        }
        let model = services.historyMenuModel
        let editor = services.settingsEditorModel
        model.refresh()
        #expect(model.items.count == 6)
        editor.maxHistoryCountText = "1"
        editor.pasteAfterSelection = false
        editor.showSourceApp = false
        #expect(editor.save())
        #expect(!model.showSourceApp && !model.pasteAfterSelection)
        #expect(model.items.count == 3 && model.items.filter(\.isPinned).count == 2)
        #expect(try service.counts(query: "").total == 6)
        model.refreshQuickItems(limit: 5)
        #expect(model.quickItems.count == 5)
        let latest = try #require(model.quickItems.first)
        model.paste(id: latest.id)
        #expect(trigger.triggerCount == 0 && writer.writes.count == 1)
        #expect(model.quickItems.first?.pasteCount == 1 && model.items.last?.pasteCount == 1)
        model.paste(id: latest.id, mode: .plainText)
        #expect(trigger.triggerCount == 1)
        editor.pasteAfterSelection = true
        #expect(editor.saveImmediateChanges())
        model.paste(id: latest.id)
        #expect(trigger.triggerCount == 2)
        model.refreshQuickItems(limit: 0)
        #expect(model.quickItems.isEmpty && model.items.count == 3)
    }

    @Test func pasteKeepsSearchPagesAndSelection() throws {
        let fixture = HistoryMenuFixture(pageSize: 2)
        for i in 0..<5 { try fixture.clipService.record(content: "match \(i)") }
        let model = fixture.model
        model.updateQuery("match")
        model.loadMore()
        let original = model.items.map(\.id)
        let last = try #require(original.last)
        model.select(id: last)
        model.pasteSelected(shouldTriggerPaste: false)
        #expect(model.items.map(\.id) == original && model.canLoadMore)
        #expect(model.selectedItemID == last && model.items.last?.pasteCount == 1)
    }

    @Test func previewCollapsesUnicodeRunsWithoutSplittingCharacters() throws {
        let fixture = HistoryMenuFixture()
        let clip = try #require(fixture.clipService.record(content: "   你\t 👨‍👩‍👧‍👦\n\n好   ").acceptedItem)
        #expect(HistoryMenuItem(clip: clip, previewLimit: 5).preview == "你 👨‍👩‍👧‍👦 好")
        #expect(HistoryMenuItem(clip: clip, previewLimit: 4).preview == "你...")
        #expect(HistoryMenuItem(clip: clip, previewLimit: 0).preview.isEmpty)
    }
}
