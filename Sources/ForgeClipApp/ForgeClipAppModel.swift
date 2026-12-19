import AppKit
import Combine
import Foundation
import ForgeClipAppSupport
import ForgeClipCore
@preconcurrency import KeyboardShortcuts

@MainActor
final class ForgeClipAppModel: ObservableObject {
    @Published private(set) var runner: ClipboardPollingRunner?
    @Published private(set) var historyMenuModel: HistoryMenuModel?
    @Published private(set) var historyPanelModel: HistoryPanelModel?
    @Published private(set) var settingsEditorModel: SettingsEditorModel?
    @Published private(set) var databasePath: String = ""
    @Published private(set) var startupError: String?

    private let pollInterval: TimeInterval = 0.5
    private var historyPanelController: HistoryPanelController?
    private let settingsWindowController = SettingsWindowController()
    private(set) var capture: CaptureCoordinator?
    private var hotkeyTasks = [Task<Void,Never>]()

    var dismissMenu: (() -> Void)?
    var monitoringDidChange: (() -> Void)?

    func runCaptureAction(_ action: CaptureCommand) {
        guard let capture else { return }
        dismissMenu?()
        if historyPanelModel?.isPresented == true { historyPanelController?.hide() }
        switch action {
        case .record: capture.start(.record, settingsWindowID: settingsWindowController.captureWindowID)
        case .region: capture.start(.area, settingsWindowID: settingsWindowController.captureWindowID)
        case .window: capture.start(.window, settingsWindowID: settingsWindowController.captureWindowID)
        case .display: capture.start(.full, settingsWindowID: settingsWindowController.captureWindowID)
        case .previous: capture.start(.previous, settingsWindowID: settingsWindowController.captureWindowID)
        case .pasteImage: capture.pinClipboard()
        case .visibility: capture.output.pins.toggle()
        case .close: capture.output.pins.closeAll()
        }
    }

    func pinHistory(_ item: HistoryMenuItem) {
        dismissMenu?()
        capture?.pinHistory(item)
    }

    init(environment: [String: String] = ProcessInfo.processInfo.environment,
         startBackgroundServices: Bool = true, pasteboardReader: PasteboardReading = SystemPasteboardReader()) {
        startAtLaunch(environment: environment, startBackgroundServices: startBackgroundServices, pasteboardReader: pasteboardReader)
    }

    func startMonitoring() {
        runner?.start(interval: pollInterval)
        monitoringDidChange?()
    }

    func stopMonitoring() {
        runner?.stop()
        monitoringDidChange?()
    }

    var menuIsOpen: () -> Bool = { false }

    var canRestartForUpdate: Bool {
        runner?.status.isRunning == true && capture?.canRestartForUpdate == true
            && !menuIsOpen() && historyPanelModel?.isPresented != true
            && ScreenPermissionGuide.shared.panel == nil && NSApp.modalWindow == nil
            && !NSApp.windows.contains { settingsWindowController.isSettingsWindow($0) && ($0.isVisible || $0.isMiniaturized) }
    }

    func quit() {
        NSApplication.shared.terminate(nil)
    }

    func showSettings() {
        guard let settingsEditorModel else {
            startupError = "设置暂不可用"
            return
        }

        dismissMenu?()
        settingsWindowController.show(model: settingsEditorModel, databasePath: databasePath, runner: runner) {
            [weak self] enabled in
            if enabled { self?.startMonitoring() } else { self?.stopMonitoring() }
        }
    }

    func toggleHistoryPanel() {
        guard let historyPanelController else {
            startupError = "历史面板暂不可用"
            return
        }

        dismissMenu?()
        capture?.cancel()
        historyPanelController.toggle()
    }

    private func startAtLaunch(environment: [String: String], startBackgroundServices: Bool,
                               pasteboardReader: PasteboardReading) {
        do {
            let resolvedPath = try ForgeClipAppBootstrap.databasePath(environment: environment)
            let services = try ForgeClipAppBootstrap.makeAppServices(
                databasePath: resolvedPath,
                settingsPath: startBackgroundServices ? nil : resolvedPath + ".settings.json",
                pasteboardReader: pasteboardReader)
            databasePath = resolvedPath
            runner = services.pollingRunner
            historyMenuModel = services.historyMenuModel
            settingsEditorModel = services.settingsEditorModel
            let panelModel = HistoryPanelModel {
                services.historyMenuModel.refresh()
            }
            historyPanelModel = panelModel
            capture = CaptureCoordinator(path:resolvedPath,services:services)
            capture?.output.changed = { [weak panelModel, weak history = services.historyMenuModel] in
                if panelModel?.isPresented == true { history?.refresh() }
            }
            historyPanelController = HistoryPanelController(
                history: services.historyMenuModel,
                panelModel: panelModel,
                runner: services.pollingRunner,
                databasePath: resolvedPath,
                openSettingsAction: { [weak self] in self?.showSettings() },
                captureAction: { [weak self] in self?.runCaptureAction(.region) },
                pinImageAction: { [weak self] item in self?.capture?.pinHistory(item) }
            )
            if startBackgroundServices {
                startHotkeyListener()
                startMonitoring()
            }
        } catch {
            startupError = "无法启动监听：\(String(describing: type(of: error)))"
        }
    }

    private func startHotkeyListener() {
        hotkeyTasks.forEach { $0.cancel() }
        hotkeyTasks = CaptureCommand.allCases.map { command in
            Task { [weak self] in
                // Freeze on the first press, without recapturing during key repeat.
                let onPress = [.region, .record, .previous, .display, .window].contains(command)
                var held = false
                for await event in KeyboardShortcuts.events(for: command.name) {
                    switch event {
                    case .keyDown:
                        if onPress && !held { self?.runCaptureAction(command) }
                        held = true
                    case .keyUp:
                        held = false
                        if !onPress { self?.runCaptureAction(command) }
                    }
                }
            }
        }
        hotkeyTasks.append(Task { [weak self] in
            for await event in KeyboardShortcuts.events(for: .showHistoryPanel) where event == .keyUp {
                self?.toggleHistoryPanel()
            }
        })
    }
}
