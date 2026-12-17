import Foundation
import Testing
@testable import ForgeClipAppSupport
@testable import ForgeClipCore

@MainActor
struct ClipboardPollingRunnerTests {
    @Test func startSchedulesOneDefaultTimerAndDuplicateStartDoesNothing() throws {
        let fixture = makeFixture()

        fixture.runner.start()
        fixture.runner.start(interval: 0.25)

        #expect(fixture.scheduler.intervals == [1.0])
        #expect(fixture.runner.status.isRunning)
    }

    @Test func timerFirePollsMonitorAndRecordsAcceptedText() throws {
        let fixture = makeFixture()

        fixture.runner.start()
        fixture.scheduler.timers[0].fire()
        fixture.pasteboard.changeCount = 1
        fixture.pasteboard.content = "swift build"
        fixture.scheduler.timers[0].fire()

        #expect(fixture.runner.status.pollCount == 2)
        #expect(fixture.runner.status.recordedCount == 1)
        #expect(fixture.runner.status.lastResult == .recorded(.shell))
        #expect(try fixture.service.recent(limit: 10).map(\.content) == ["swift build"])
    }

    @Test func skippedResultsUpdateSanitizedCounters() throws {
        let fixture = makeFixture()

        fixture.runner.start()
        fixture.scheduler.timers[0].fire()
        fixture.pasteboard.changeCount = 1
        fixture.pasteboard.content = nil
        fixture.scheduler.timers[0].fire()
        fixture.pasteboard.changeCount = 2
        fixture.pasteboard.content = "token: <redacted>"
        fixture.scheduler.timers[0].fire()

        #expect(fixture.runner.status.pollCount == 3)
        #expect(fixture.runner.status.recordedCount == 0)
        #expect(fixture.runner.status.skippedCount == 2)
        #expect(fixture.runner.status.lastResult == .skipped(.sensitiveContent))
        #expect(try fixture.service.recent(limit: 10).isEmpty)
    }

    @Test func captureWriteIsNotPolledTwiceAndNextExternalCopyIsRecorded() throws {
        let fixture = makeFixture()
        fixture.runner.start()
        fixture.scheduler.timers[0].fire()
        fixture.pasteboard.changeCount = 3
        fixture.pasteboard.content = "synthetic image placeholder"
        fixture.runner.acknowledgeWrite(changeCount: 3)
        fixture.scheduler.timers[0].fire()
        #expect(fixture.runner.status.lastResult == .unchanged)
        #expect(try fixture.service.recent(limit: 10).isEmpty)
        fixture.pasteboard.changeCount = 4
        fixture.pasteboard.content = "synthetic external text"
        fixture.scheduler.timers[0].fire()
        #expect(try fixture.service.recent(limit: 10).count == 1)
    }

    @Test func stopInvalidatesTimerAndMarksRunnerStopped() {
        let fixture = makeFixture()

        fixture.runner.start()
        fixture.runner.stop()

        #expect(fixture.scheduler.timers[0].invalidateCallCount == 1)
        #expect(!fixture.runner.status.isRunning)
    }

    @Test func bootstrapUsesDatabasePathEnvironmentOverride() throws {
        let path = FileManager.default.temporaryDirectory
            .appendingPathComponent("ForgeClipAppBootstrap-\(UUID().uuidString)")
            .appendingPathComponent("forgeclip.sqlite")
            .path

        let resolved = try ForgeClipAppBootstrap.databasePath(
            environment: ["FORGECLIP_DATABASE_PATH": path]
        )

        #expect(resolved == path)
    }

    @Test func bootstrapCreatesPollingRunnerWithSQLiteStore() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ForgeClipAppBootstrap-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let path = directory.appendingPathComponent("forgeclip.sqlite").path
        let scheduler = ManualPollingScheduler()

        let runner = try ForgeClipAppBootstrap.makePollingRunner(
            databasePath: path,
            scheduler: scheduler
        )

        runner.start()

        #expect(scheduler.intervals == [1.0])
        #expect(runner.status.isRunning)
    }

    @MainActor
    @Test func bootstrapCreatesAppServicesWithHistoryMenuModel() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ForgeClipAppBootstrap-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let path = directory.appendingPathComponent("forgeclip.sqlite").path
        let scheduler = ManualPollingScheduler()

        let services = try ForgeClipAppBootstrap.makeAppServices(
            databasePath: path,
            scheduler: scheduler
        )

        services.pollingRunner.start()
        services.historyMenuModel.refresh()

        #expect(scheduler.intervals == [1.0])
        #expect(services.pollingRunner.status.isRunning)
        #expect(services.historyMenuModel.items.isEmpty)
    }

    @MainActor
    @Test func bootstrapCreatesAppServicesWithSettingsService() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ForgeClipAppBootstrap-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let databasePath = directory.appendingPathComponent("forgeclip.sqlite").path
        let settingsPath = directory.appendingPathComponent("settings.json").path
        var settings = ForgeClipSettings.defaults
        settings.maxHistoryCount = 12
        settings.maxContentLength = 512
        settings.excludedBundleIDs.append("com.example.PrivateEditor")
        try JSONSettingsStore(path: settingsPath).save(settings)

        let services = try ForgeClipAppBootstrap.makeAppServices(
            databasePath: databasePath,
            settingsPath: settingsPath,
            scheduler: ManualPollingScheduler()
        )

        #expect(services.settingsService.settings.maxHistoryCount == 12)
        #expect(services.settingsService.settings.maxContentLength == 512)
        #expect(services.settingsService.settings.excludedBundleIDs.contains("com.example.PrivateEditor"))
        #expect(services.settingsEditorModel.maxHistoryCountText == "12")
        #expect(services.settingsEditorModel.maxContentLengthText == "512")
    }

    @MainActor
    @Test func bootstrapHistoryMenuDisplayLimitFollowsMaxHistorySetting() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ForgeClipAppBootstrap-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let databasePath = directory.appendingPathComponent("forgeclip.sqlite").path
        let settingsPath = directory.appendingPathComponent("settings.json").path
        var settings = ForgeClipSettings.defaults
        settings.maxHistoryCount = 1_001
        try JSONSettingsStore(path: settingsPath).save(settings)
        let store = try SQLiteClipStore(path: databasePath)
        for index in 0..<1_001 {
            let timestamp = Date(timeIntervalSince1970: Double(index))
            try store.save(ClipItem(
                id: "clip_\(index)",
                content: "clip \(index)",
                contentHash: "hash_\(index)",
                contentType: .text,
                createdAt: timestamp,
                updatedAt: timestamp,
                lastCopiedAt: timestamp
            ))
        }

        let services = try ForgeClipAppBootstrap.makeAppServices(
            databasePath: databasePath,
            settingsPath: settingsPath,
            scheduler: ManualPollingScheduler()
        )

        services.historyMenuModel.refresh()

        #expect(services.historyMenuModel.items.count == 50)
        #expect(services.historyMenuModel.items.first?.preview == "clip 1000")

        while services.historyMenuModel.canLoadMore {
            services.historyMenuModel.loadMore()
        }

        #expect(services.historyMenuModel.items.count == 1_001)
        #expect(services.historyMenuModel.items.last?.preview == "clip 0")
    }

    private func makeFixture() -> PollingFixture {
        let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            sourceApplicationProvider: FixedSourceApplicationProvider(),
            exclusionChecker: FixedExclusionChecker(),
            service: service
        )
        let scheduler = ManualPollingScheduler()
        let runner = ClipboardPollingRunner(monitor: monitor, scheduler: scheduler)
        return PollingFixture(
            pasteboard: pasteboard,
            service: service,
            scheduler: scheduler,
            runner: runner
        )
    }
}

private struct PollingFixture {
    var pasteboard: FakePasteboardReader
    var service: ClipService
    var scheduler: ManualPollingScheduler
    var runner: ClipboardPollingRunner
}

private final class FakePasteboardReader: PasteboardReading {
    var changeCount: Int
    var content: String?

    init(changeCount: Int, content: String?) {
        self.changeCount = changeCount
        self.content = content
    }

    func stringContent() -> String? {
        content
    }
}

private struct FixedSourceApplicationProvider: SourceApplicationProviding {
    func currentSourceApplication() -> SourceApplication? {
        nil
    }
}

private struct FixedExclusionChecker: AppExclusionChecking {
    func isExcluded(_ application: SourceApplication?) -> Bool {
        false
    }
}

private final class ManualPollingScheduler: ClipboardPollingScheduling {
    private(set) var intervals: [TimeInterval] = []
    private(set) var timers: [ManualPollingTimer] = []

    func schedule(every interval: TimeInterval, _ action: @escaping () -> Void) -> PollingTimer {
        intervals.append(interval)
        let timer = ManualPollingTimer(action: action)
        timers.append(timer)
        return timer
    }
}

private final class ManualPollingTimer: PollingTimer {
    private let action: () -> Void
    private(set) var invalidateCallCount = 0

    init(action: @escaping () -> Void) {
        self.action = action
    }

    func fire() {
        action()
    }

    func invalidate() {
        invalidateCallCount += 1
    }
}
