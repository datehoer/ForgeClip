import AppKit
import Combine
import Foundation
import ForgeClipAppSupport
@preconcurrency import KeyboardShortcuts

@MainActor
final class ForgeClipAppModel: ObservableObject {
    @Published private(set) var runner: ClipboardPollingRunner?
    @Published private(set) var historyMenuModel: HistoryMenuModel?
    @Published private(set) var historyPanelModel: HistoryPanelModel?
    @Published private(set) var settingsEditorModel: SettingsEditorModel?
    @Published private(set) var databasePath: String = ""
    @Published private(set) var startupError: String?

    private let pollInterval: TimeInterval = 1.0
    private var historyPanelController: HistoryPanelController?
    private var hotkeyTask: Task<Void, Never>?

    init() {
        startAtLaunch()
    }

    func startMonitoring() {
        runner?.start(interval: pollInterval)
    }

    func stopMonitoring() {
        runner?.stop()
    }

    func quit() {
        NSApplication.shared.terminate(nil)
    }

    func toggleHistoryPanel() {
        guard let historyPanelController else {
            startupError = "History panel unavailable"
            return
        }

        historyPanelController.toggle()
    }

    private func startAtLaunch() {
        do {
            let resolvedPath = try ForgeClipAppBootstrap.databasePath()
            let services = try ForgeClipAppBootstrap.makeAppServices(databasePath: resolvedPath)
            databasePath = resolvedPath
            runner = services.pollingRunner
            historyMenuModel = services.historyMenuModel
            settingsEditorModel = services.settingsEditorModel
            let panelModel = HistoryPanelModel {
                services.historyMenuModel.refresh()
            }
            historyPanelModel = panelModel
            historyPanelController = HistoryPanelController(
                history: services.historyMenuModel,
                panelModel: panelModel,
                runner: services.pollingRunner,
                databasePath: resolvedPath
            )
            startHotkeyListener()
            services.historyMenuModel.refresh()
            services.pollingRunner.start(interval: pollInterval)
        } catch {
            startupError = "Unable to start monitoring: \(String(describing: type(of: error)))"
        }
    }

    private func startHotkeyListener() {
        hotkeyTask?.cancel()
        hotkeyTask = Task { [weak self] in
            for await event in KeyboardShortcuts.events(for: .showHistoryPanel) where event == .keyUp {
                self?.toggleHistoryPanel()
            }
        }
    }
}
