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
        try ForgeClipDatabase.databasePath(environment: environment)
    }

    @MainActor
    public static func makePollingRunner(
        databasePath: String,
        scheduler: ClipboardPollingScheduling = FoundationPollingScheduler()
    ) throws -> ClipboardPollingRunner {
        let service = try ClipStorage(path: databasePath).service()
        let monitor = ClipboardMonitor(
            pasteboard: SystemPasteboardReader(),
            sourceApplicationProvider: WorkspaceSourceApplicationProvider(),
            exclusionChecker: StaticAppExclusionChecker(),
            service: service
        )

        return ClipboardPollingRunner(monitor: monitor, scheduler: scheduler, databasePath: databasePath)
    }

    @MainActor
    public static func makeAppServices(
        databasePath: String,
        settingsPath: String? = nil,
        scheduler: ClipboardPollingScheduling = FoundationPollingScheduler(),
        pasteboardReader: PasteboardReading = SystemPasteboardReader(),
        sourceProvider: SourceApplicationProviding = WorkspaceSourceApplicationProvider(),
        pasteboardWriter: PasteboardWriting = SystemPasteboardWriter(),
        pasteTrigger: PasteTriggering = SystemPasteTrigger()
    ) throws -> ForgeClipAppServices {
        let resolvedSettingsPath = try settingsPath ?? ForgeClipSettings.defaultSettingsPath()
        let settingsService = try SettingsService(
            store: JSONSettingsStore(path: resolvedSettingsPath)
        )
        let settings = settingsService.settings
        let storage = try ClipStorage(path: databasePath)
        let imageStore = storage.files
        let service = storage.service(settingsProvider: { settingsService.settings })
        let monitor = ClipboardMonitor(
            pasteboard: pasteboardReader,
            sourceApplicationProvider: sourceProvider,
            exclusionChecker: SettingsAppExclusionChecker(settingsService: settingsService),
            service: service
        )
        let runner = ClipboardPollingRunner(
            monitor: monitor, scheduler: scheduler, databasePath: databasePath, settings: { settingsService.settings }
        )
        let pasteService = PasteService(
            clipService: service,
            pasteboardWriter: pasteboardWriter,
            pasteTrigger: pasteTrigger,
            imageStore: imageStore,
            acknowledgeWrite: { [weak monitor] in monitor?.acknowledgeWrite(changeCount: $0) }
        )
        let historyMenuModel = HistoryMenuModel(
            clipService: service,
            pasteService: pasteService,
            limit: settings.maxHistoryCount
        )
        historyMenuModel.applySettings(settings)
        let settingsEditorModel = SettingsEditorModel(settingsService: settingsService)
        settingsEditorModel.didSave = { [weak historyMenuModel] in historyMenuModel?.applySettings($0) }

        return ForgeClipAppServices(
            pollingRunner: runner,
            historyMenuModel: historyMenuModel,
            settingsService: settingsService,
            settingsEditorModel: settingsEditorModel
        )
    }
}
