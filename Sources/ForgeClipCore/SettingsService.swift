import Foundation

public protocol SettingsStoring {
    func load() throws -> ForgeClipSettings
    func save(_ settings: ForgeClipSettings) throws
}

public final class JSONSettingsStore: SettingsStoring {
    private let url: URL
    private let fileManager: FileManager
    private let decoder = JSONDecoder()

    public init(path: String, fileManager: FileManager = .default) {
        self.url = URL(fileURLWithPath: path)
        self.fileManager = fileManager
    }

    public func load() throws -> ForgeClipSettings {
        guard fileManager.fileExists(atPath: url.path) else {
            return .defaults
        }

        let data = try Data(contentsOf: url)
        return try decoder.decode(ForgeClipSettings.self, from: data)
    }

    public func save(_ settings: ForgeClipSettings) throws {
        let directory = url.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(settings)
        try data.write(to: url, options: .atomic)
    }
}

public final class SettingsService {
    private let store: SettingsStoring
    public private(set) var settings: ForgeClipSettings

    public init(store: SettingsStoring) throws {
        self.store = store
        self.settings = try store.load()
    }

    public func update(_ transform: (inout ForgeClipSettings) -> Void) throws {
        var next = settings
        transform(&next)
        try store.save(next)
        settings = next
    }
}

public struct SettingsAppExclusionChecker: AppExclusionChecking {
    private let settingsService: SettingsService
    private let defaultAppNameChecker: StaticAppExclusionChecker

    public init(settingsService: SettingsService) {
        self.settingsService = settingsService
        self.defaultAppNameChecker = StaticAppExclusionChecker(bundleIDs: [], appNames: StaticAppExclusionChecker.defaultAppNames)
    }

    public func isExcluded(_ application: SourceApplication?) -> Bool {
        guard let application else {
            return false
        }

        let excludedBundleIDs = Set(settingsService.settings.excludedBundleIDs.map { $0.lowercased() })
        if let bundleID = application.bundleID?.lowercased(), !bundleID.isEmpty {
            return excludedBundleIDs.contains(bundleID)
        }

        return defaultAppNameChecker.isExcluded(application)
    }
}
