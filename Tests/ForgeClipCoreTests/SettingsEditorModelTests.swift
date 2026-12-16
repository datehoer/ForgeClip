import Foundation
import Testing
@testable import ForgeClipAppSupport
@testable import ForgeClipCore

@MainActor
struct SettingsEditorModelTests {
    @Test func savePersistsValidatedSettings() throws {
        let path = try temporarySettingsPath()
        let service = try SettingsService(store: JSONSettingsStore(path: path))
        let model = SettingsEditorModel(settingsService: service)

        model.maxHistoryCountText = "250"
        model.maxContentLengthText = "4096"
        model.enableSensitiveDetection = false
        model.recordSensitiveContent = true
        model.pasteAfterSelection = false
        model.showSourceApp = false

        #expect(model.save())

        let reopened = try SettingsService(store: JSONSettingsStore(path: path))
        #expect(reopened.settings.maxHistoryCount == 250)
        #expect(reopened.settings.maxContentLength == 4096)
        #expect(!reopened.settings.enableSensitiveDetection)
        #expect(reopened.settings.recordSensitiveContent)
        #expect(!reopened.settings.pasteAfterSelection)
        #expect(!reopened.settings.showSourceApp)
        #expect(model.lastErrorMessage == nil)
    }

    @Test func invalidNumericFieldsDoNotPersist() throws {
        let path = try temporarySettingsPath()
        let service = try SettingsService(store: JSONSettingsStore(path: path))
        let model = SettingsEditorModel(settingsService: service)

        model.maxHistoryCountText = "0"

        #expect(!model.save())
        #expect(model.lastErrorMessage == "最多保留记录必须是正整数")

        let reopened = try SettingsService(store: JSONSettingsStore(path: path))
        #expect(reopened.settings.maxHistoryCount == ForgeClipSettings.defaultMaxHistoryCount)
    }

    @Test func switchesApplyWhileNumericFieldIsBeingEdited() throws {
        let path = try temporarySettingsPath()
        let service = try SettingsService(store: JSONSettingsStore(path: path))
        let model = SettingsEditorModel(settingsService: service)

        model.maxHistoryCountText = ""
        model.enableSensitiveDetection = false
        #expect(model.saveImmediateChanges())

        let reopened = try SettingsService(store: JSONSettingsStore(path: path))
        #expect(!reopened.settings.enableSensitiveDetection)
        #expect(reopened.settings.maxHistoryCount == ForgeClipSettings.defaultMaxHistoryCount)
        #expect(model.maxHistoryCountText.isEmpty)
    }

    @Test func excludedBundleIDEditingNormalizesDeduplicatesRemovesAndPersists() throws {
        let path = try temporarySettingsPath()
        let service = try SettingsService(store: JSONSettingsStore(path: path))
        let model = SettingsEditorModel(settingsService: service)

        model.newExcludedBundleID = "  COM.EXAMPLE.PrivateEditor  "
        #expect(model.addExcludedBundleID())
        model.newExcludedBundleID = "com.example.privateeditor"
        #expect(!model.addExcludedBundleID())
        model.removeExcludedBundleID("com.bitwarden.desktop")

        #expect(model.excludedBundleIDs.contains("com.example.privateeditor"))
        #expect(!model.excludedBundleIDs.contains("com.bitwarden.desktop"))
        #expect(model.save())

        let reopened = try SettingsService(store: JSONSettingsStore(path: path))
        #expect(reopened.settings.excludedBundleIDs.contains("com.example.privateeditor"))
        #expect(!reopened.settings.excludedBundleIDs.contains("com.bitwarden.desktop"))
    }

    private func temporarySettingsPath() throws -> String {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ForgeClipSettingsEditorTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("settings.json").path
    }
}
