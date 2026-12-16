import Foundation
import ForgeClipCore

public struct ForgeClipAppServices {
    public var pollingRunner: ClipboardPollingRunner
    public var historyMenuModel: HistoryMenuModel
    public var settingsService: SettingsService
    public var settingsEditorModel: SettingsEditorModel

    public init(
        pollingRunner: ClipboardPollingRunner,
        historyMenuModel: HistoryMenuModel,
        settingsService: SettingsService,
        settingsEditorModel: SettingsEditorModel
    ) {
        self.pollingRunner = pollingRunner
        self.historyMenuModel = historyMenuModel
        self.settingsService = settingsService
        self.settingsEditorModel = settingsEditorModel
    }
}

public enum ForgeClipAppBootstrap {
    public static func databasePath(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) throws -> String {
        if let override = environment["FORGECLIP_DATABASE_PATH"]?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !override.isEmpty {
            return override
        }

        return try ForgeClipDatabase.defaultDatabasePath()
    }

    public static func makePollingRunner(
        databasePath: String,
        scheduler: ClipboardPollingScheduling = FoundationPollingScheduler()
    ) throws -> ClipboardPollingRunner {
        let store = try SQLiteClipStore(path: databasePath)
        let imageStore = try FileClipImageStore(
            rootDirectory: ForgeClipDatabase.assetsDirectory(forDatabasePath: databasePath)
        )
        let service = ClipService(store: store, processor: ClipProcessor(), imageStore: imageStore)
        let monitor = ClipboardMonitor(
            pasteboard: SystemPasteboardReader(),
            sourceApplicationProvider: WorkspaceSourceApplicationProvider(),
            exclusionChecker: StaticAppExclusionChecker(),
            service: service
        )

        return ClipboardPollingRunner(monitor: monitor, scheduler: scheduler)
    }

    @MainActor
    public static func makeAppServices(
        databasePath: String,
        settingsPath: String? = nil,
        scheduler: ClipboardPollingScheduling = FoundationPollingScheduler(),
        pasteboardWriter: PasteboardWriting = SystemPasteboardWriter(),
        pasteTrigger: PasteTriggering = SystemPasteTrigger()
    ) throws -> ForgeClipAppServices {
        let resolvedSettingsPath = try settingsPath ?? ForgeClipSettings.defaultSettingsPath()
        let settingsService = try SettingsService(
            store: JSONSettingsStore(path: resolvedSettingsPath)
        )
        let settings = settingsService.settings
        let store = try SQLiteClipStore(path: databasePath)
        let imageStore = try FileClipImageStore(
            rootDirectory: ForgeClipDatabase.assetsDirectory(forDatabasePath: databasePath)
        )
        let service = ClipService(
            store: store,
            processor: ClipProcessor(
                maxContentLength: settings.maxContentLength,
                skipSensitiveContent: settings.shouldSkipSensitiveContent
            ),
            imageStore: imageStore,
            maxHistoryCount: settings.maxHistoryCount,
            settingsProvider: { settingsService.settings }
        )
        let monitor = ClipboardMonitor(
            pasteboard: SystemPasteboardReader(),
            sourceApplicationProvider: WorkspaceSourceApplicationProvider(),
            exclusionChecker: SettingsAppExclusionChecker(settingsService: settingsService),
            service: service
        )
        let runner = ClipboardPollingRunner(monitor: monitor, scheduler: scheduler)
        let pasteService = PasteService(
            clipService: service,
            pasteboardWriter: pasteboardWriter,
            pasteTrigger: pasteTrigger,
            imageStore: imageStore
        )
        let historyMenuModel = HistoryMenuModel(
            clipService: service,
            pasteService: pasteService,
            limit: settings.maxHistoryCount
        )
        let settingsEditorModel = SettingsEditorModel(settingsService: settingsService)

        return ForgeClipAppServices(
            pollingRunner: runner,
            historyMenuModel: historyMenuModel,
            settingsService: settingsService,
            settingsEditorModel: settingsEditorModel
        )
    }
}
