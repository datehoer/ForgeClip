import AppKit
import GRDB
import Testing
@testable import ForgeClipCore
@testable import ForgeClipAppSupport

private final class TestBoard: PasteboardReading, SourceApplicationProviding {
    var changeCount = 0
    var isPrivate = false
    var declaredSourceBundleID: String?
    var app = SourceApplication(name: "Editor", bundleID: "test.editor")
    var text = "fixture"
    var reads = 0
    var replaceOnRead = false
    func currentSourceApplication() -> SourceApplication? { app }
    func stringContent() -> String? {
        reads += 1
        if replaceOnRead { changeCount += 1 }
        return text
    }
    func imageContent() -> ClipboardImageContent? { reads += 1; return nil }
    func copy(_ value: String) { changeCount += 1; text = value }
}

@MainActor
struct ClipboardSafetyTests {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private var path: String { root.appendingPathComponent("test.sqlite").path }
    private let board = TestBoard()
    private let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
    private var monitor: ClipboardMonitor {
        ClipboardMonitor(pasteboard: board, sourceApplicationProvider: board,
                         exclusionChecker: StaticAppExclusionChecker(), service: service)
    }

    @Test func startAndResumeConsumeOnlyTheBaseline() throws {
        let runner = ClipboardPollingRunner(monitor: monitor, scheduler: FoundationPollingScheduler())
        defer { runner.stop() }
        runner.start(interval: 3600)
        board.copy("first fixture")
        runner.start()
        #expect(board.reads == 0)
        #expect(runner.poll().recordedCount == 1)
        runner.stop()
        board.copy("paused fixture")
        _ = runner.poll()
        runner.start(interval: 3600)
        #expect(runner.poll().lastResult == .unchanged)
        #expect(board.reads == 1)
        board.copy("resumed fixture")
        #expect(runner.poll().recordedCount == 2)
        #expect(runner.poll().recordedCount == 2)
        #expect(try service.count(query: "paused") == 0)
        #expect(try service.recent(limit: 2).map(\.copyCount) == [1, 1])
    }

    @Test func excludeBeforeReadingAndQuarantineSwitchRevision() throws {
        let m = monitor
        let normal = board.app
        let excluded = SourceApplication(name: "Passwords", bundleID: "com.apple.Passwords")
        m.beginMonitoring()
        board.app = excluded
        m.applicationDidActivate(excluded)
        board.copy("blocked fixture")
        board.app = normal
        m.applicationDidActivate(normal)
        #expect(try m.poll() == .excludedApp(normal))
        board.isPrivate = true
        board.copy("marked fixture")
        #expect(try m.poll() == .skipped(.sensitiveContent))
        board.isPrivate = false
        board.declaredSourceBundleID = excluded.bundleID
        board.copy("declared fixture")
        _ = try m.poll()
        board.declaredSourceBundleID = nil
        board.app = excluded
        board.copy("excluded fixture")
        _ = try m.poll()
        #expect(board.reads == 0)
        #expect(try service.count() == 0)
        board.app = normal
        m.applicationDidActivate(normal)
        board.copy("permitted fixture")
        _ = try m.poll()
        #expect(try service.count() == 1)
        board.replaceOnRead = true
        board.copy("racing fixture")
        _ = try m.poll()
        #expect(try service.count() == 1)
    }

    @Test func removedBundleIDWinsOverDefaultName() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let settings = try SettingsService(store: JSONSettingsStore(path: root.appendingPathComponent("prefs").path))
        let checker = SettingsAppExclusionChecker(settingsService: settings)
        let app = SourceApplication(name: "Passwords", bundleID: "com.apple.Passwords")
        #expect(checker.isExcluded(app))
        try settings.update { $0.excludedBundleIDs.removeAll { $0 == app.bundleID } }
        #expect(!checker.isExcluded(app))
        #expect(checker.isExcluded(SourceApplication(name: "Passwords")))
    }

    @Test func lockRetryKeepsOriginalRevisionSourceAndTime() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let app = try ForgeClipAppBootstrap.makeAppServices(
            databasePath: path, settingsPath: root.appendingPathComponent("settings").path,
            pasteboardReader: board, sourceProvider: board)
        let runner = app.pollingRunner
        runner.start(interval: 3600)
        defer { runner.stop() }
        let db = try SQLiteClipStore(path: path)
        var config = Configuration()
        config.allowsUnsafeTransactions = true
        let other = try DatabaseQueue(path: path, configuration: config)
        try await other.writeWithoutTransaction { try $0.execute(sql: "BEGIN IMMEDIATE") }
        let date = Date(timeIntervalSince1970: 12345)
        board.copy("original fixture")
        runner.poll(now: date)
        try await Task.sleep(for: .milliseconds(160))
        #expect(try db.itemCount() == 0)
        board.app = SourceApplication(name: "Other", bundleID: "test.other")
        board.copy("next fixture")
        runner.poll()
        try await other.writeWithoutTransaction { try $0.execute(sql: "ROLLBACK") }
        for _ in 0..<100 where runner.status.recordedCount < 2 { try await Task.sleep(for: .milliseconds(20)) }
        #expect(runner.status.recordedCount == 2)
        let rows = try db.recentItems(limit: 5)
        #expect(rows.map(\.copyCount) == [1, 1])
        #expect(rows.map(\.sourceBundleID) == ["test.other", "test.editor"])
        #expect(rows.last?.lastCopiedAt == date)
        #expect(runner.poll().lastResult == .unchanged)
    }

    @Test func pauseCancelsPendingRetryAndSkipsPausedVersion() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let app = try ForgeClipAppBootstrap.makeAppServices(
            databasePath: path, settingsPath: root.appendingPathComponent("settings").path,
            pasteboardReader: board, sourceProvider: board)
        let runner = app.pollingRunner
        runner.start(interval: 3600)
        defer { runner.stop() }
        var config = Configuration()
        config.allowsUnsafeTransactions = true
        let other = try DatabaseQueue(path: path, configuration: config)
        try await other.writeWithoutTransaction { try $0.execute(sql: "BEGIN IMMEDIATE") }
        board.copy("before pause")
        runner.poll()
        try await Task.sleep(for: .milliseconds(130))
        runner.stop()
        board.copy("during pause")
        runner.start(interval: 3600)
        #expect(runner.poll().lastResult == .unchanged)
        try await other.writeWithoutTransaction { try $0.execute(sql: "ROLLBACK") }
        board.copy("after resume")
        runner.poll()
        for _ in 0..<100 where runner.status.recordedCount < 1 { try await Task.sleep(for: .milliseconds(10)) }
        let rows = try SQLiteClipStore(path: path).recentItems(limit: 5)
        #expect(rows.map(\.content) == ["after resume"])
    }

    @Test func privateMarkersAndOwnedPasteRevisionsOnIsolatedBoard() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let pb = NSPasteboard.withUniqueName()
        defer { pb.releaseGlobally() }
        let reader = SystemPasteboardReader(pasteboard: pb)
        for marker in ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType"] {
            pb.clearContents()
            #expect(pb.setData(Data(), forType: .init(marker)))
            #expect(reader.isPrivate)
        }
        let app = try ForgeClipAppBootstrap.makeAppServices(
            databasePath: path, settingsPath: root.appendingPathComponent("settings").path,
            pasteboardReader: reader, sourceProvider: board, pasteboardWriter: SystemPasteboardWriter(pasteboard: pb))
        let runner = app.pollingRunner
        runner.start(interval: 3600)
        defer { runner.stop() }
        let saved = try ClipStorage(path: path).service()
        let text = try #require(try saved.record(content: "text fixture", sourceAppName: "Original").acceptedItem)
        let image = ClipboardImageContent(data: Data([1, 2]), pasteboardType: "public.png", fileExtension: "png")
        let graphic = try #require(try saved.record(image: image, sourceAppName: "Original").acceptedItem)
        for item in [text, graphic] {
            _ = try #require(app.historyMenuModel.paste(id: item.id, shouldTriggerPaste: false))
            #expect(runner.poll().lastResult == .unchanged)
            let after = try #require(try saved.get(id: item.id))
            #expect(after.copyCount == 1 && after.pasteCount == 1 && after.sourceAppName == "Original")
        }
        _ = try #require(app.historyMenuModel.paste(id: text.id, shouldTriggerPaste: false))
        pb.clearContents()
        #expect(pb.setString("external fixture", forType: .string))
        runner.poll()
        for _ in 0..<100 where runner.status.recordedCount == 0 { try await Task.sleep(for: .milliseconds(10)) }
        #expect(try saved.count(query: "external fixture") == 1)
        #expect(try saved.count() == 3)
    }
}
