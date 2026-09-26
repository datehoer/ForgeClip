import Foundation

public struct ForgeClipSettings: Codable, Equatable, Sendable {
    public static let defaultMaxHistoryCount = 1000
    public static let defaultMaxContentLength = 20_000

    public static let defaultExcludedBundleIDs = [
        "com.1password.1password",
        "com.agilebits.onepassword7",
        "com.bitwarden.desktop",
        "org.keepassxc.keepassxc",
        "com.apple.Passwords",
        "com.apple.keychainaccess",
        "com.apple.loginwindow"
    ]

    public static let defaults = ForgeClipSettings(
        maxHistoryCount: defaultMaxHistoryCount,
        maxContentLength: defaultMaxContentLength,
        launchAtLogin: false,
        recordSensitiveContent: false,
        enableSensitiveDetection: true,
        defaultHotkey: "command+shift+v",
        pasteAfterSelection: true,
        showSourceApp: true,
        excludedBundleIDs: defaultExcludedBundleIDs
    )

    public var maxHistoryCount: Int
    public var maxContentLength: Int
    public var launchAtLogin: Bool
    public var recordSensitiveContent: Bool
    public var enableSensitiveDetection: Bool
    public var defaultHotkey: String
    public var pasteAfterSelection: Bool
    public var showSourceApp: Bool
    public var excludedBundleIDs: [String]

    public init(
        maxHistoryCount: Int,
        maxContentLength: Int,
        launchAtLogin: Bool,
        recordSensitiveContent: Bool,
        enableSensitiveDetection: Bool,
        defaultHotkey: String,
        pasteAfterSelection: Bool,
        showSourceApp: Bool,
        excludedBundleIDs: [String]
    ) {
        self.maxHistoryCount = maxHistoryCount
        self.maxContentLength = maxContentLength
        self.launchAtLogin = launchAtLogin
        self.recordSensitiveContent = recordSensitiveContent
        self.enableSensitiveDetection = enableSensitiveDetection
        self.defaultHotkey = defaultHotkey
        self.pasteAfterSelection = pasteAfterSelection
        self.showSourceApp = showSourceApp
        self.excludedBundleIDs = excludedBundleIDs
    }

    public var shouldSkipSensitiveContent: Bool {
        enableSensitiveDetection && !recordSensitiveContent
    }

    public static func defaultSettingsPath(fileManager: FileManager = .default) throws -> String {
        let directory = try ForgeClipDatabase.defaultApplicationSupportDirectory(fileManager: fileManager)
        return directory.appendingPathComponent("settings.json").path
    }
}
