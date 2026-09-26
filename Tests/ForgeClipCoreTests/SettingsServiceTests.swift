import Foundation
import Testing
@testable import ForgeClipCore

struct SettingsServiceTests {
    @Test func missingSettingsFileLoadsDefaultsWithoutCreatingFile() throws {
        let path = try temporarySettingsPath()
        let store = JSONSettingsStore(path: path)

        let settings = try store.load()

        #expect(settings.maxHistoryCount == 1000)
        #expect(settings.maxContentLength == 20_000)
        #expect(!settings.recordSensitiveContent)
        #expect(settings.enableSensitiveDetection)
        #expect(settings.defaultHotkey == "command+shift+v")
        #expect(settings.excludedBundleIDs.contains("com.bitwarden.desktop"))
        #expect(!FileManager.default.fileExists(atPath: path))
    }

    @Test func settingsStorePersistsSavedValues() throws {
        let path = try temporarySettingsPath()
        let store = JSONSettingsStore(path: path)
        var settings = ForgeClipSettings.defaults
        settings.maxHistoryCount = 25
        settings.maxContentLength = 4096
        settings.excludedBundleIDs.append("com.example.PrivateEditor")

        try store.save(settings)
        let reloaded = try JSONSettingsStore(path: path).load()

        #expect(reloaded.maxHistoryCount == 25)
        #expect(reloaded.maxContentLength == 4096)
        #expect(reloaded.excludedBundleIDs.contains("com.example.PrivateEditor"))
    }

    @Test func settingsServiceUpdatesAndPersistsCachedSettings() throws {
        let path = try temporarySettingsPath()
        let service = try SettingsService(store: JSONSettingsStore(path: path))

        try service.update { settings in
            settings.maxHistoryCount = 50
            settings.excludedBundleIDs.append("com.example.SecretNotes")
        }

        #expect(service.settings.maxHistoryCount == 50)
        #expect(service.settings.excludedBundleIDs.contains("com.example.SecretNotes"))

        let reopened = try SettingsService(store: JSONSettingsStore(path: path))
        #expect(reopened.settings.maxHistoryCount == 50)
        #expect(reopened.settings.excludedBundleIDs.contains("com.example.SecretNotes"))
    }

    @Test func settingsBackedExclusionCheckerUsesDefaultsAndCustomBundleIDs() throws {
        let path = try temporarySettingsPath()
        let service = try SettingsService(store: JSONSettingsStore(path: path))
        try service.update { settings in
            settings.excludedBundleIDs.append("com.example.PrivateEditor")
        }
        let checker = SettingsAppExclusionChecker(settingsService: service)

        #expect(checker.isExcluded(SourceApplication(name: "Bitwarden", bundleID: "com.bitwarden.desktop")))
        #expect(checker.isExcluded(SourceApplication(name: "Private Editor", bundleID: "com.example.privateeditor")))
        #expect(!checker.isExcluded(SourceApplication(name: "Terminal", bundleID: "com.apple.Terminal")))
    }

    private func temporarySettingsPath() throws -> String {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ForgeClipSettingsTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("settings.json").path
    }
}
