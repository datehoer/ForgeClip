import Combine
import Foundation
import ForgeClipCore

@MainActor
public final class SettingsEditorModel: ObservableObject {
    @Published public var maxHistoryCountText: String
    @Published public var maxContentLengthText: String
    @Published public var launchAtLogin: Bool
    @Published public var recordSensitiveContent: Bool
    @Published public var enableSensitiveDetection: Bool
    @Published public var defaultHotkey: String
    @Published public var pasteAfterSelection: Bool
    @Published public var showSourceApp: Bool
    @Published public var newExcludedBundleID: String = ""
    @Published public private(set) var excludedBundleIDs: [String]
    @Published public private(set) var lastErrorMessage: String?
    @Published public private(set) var lastSavedMessage: String?

    private let settingsService: SettingsService
    var didSave: ((ForgeClipSettings) -> Void)?

    public init(settingsService: SettingsService) {
        self.settingsService = settingsService
        let settings = settingsService.settings
        maxHistoryCountText = "\(settings.maxHistoryCount)"
        maxContentLengthText = "\(settings.maxContentLength)"
        launchAtLogin = settings.launchAtLogin
        recordSensitiveContent = settings.recordSensitiveContent
        enableSensitiveDetection = settings.enableSensitiveDetection
        defaultHotkey = settings.defaultHotkey
        pasteAfterSelection = settings.pasteAfterSelection
        showSourceApp = settings.showSourceApp
        excludedBundleIDs = Self.normalizedBundleIDs(settings.excludedBundleIDs)
    }

    @discardableResult
    public func addExcludedBundleID() -> Bool {
        let normalized = Self.normalizedBundleID(newExcludedBundleID)
        guard !normalized.isEmpty, !normalized.contains(where: \.isWhitespace) else {
            lastErrorMessage = "请输入有效的应用标识符"
            return false
        }
        guard !excludedBundleIDs.contains(normalized) else {
            lastErrorMessage = "该应用已在排除列表中"
            return false
        }

        excludedBundleIDs.append(normalized)
        excludedBundleIDs.sort()
        newExcludedBundleID = ""
        lastErrorMessage = nil
        lastSavedMessage = nil
        return true
    }

    public func removeExcludedBundleID(_ bundleID: String) {
        let normalized = Self.normalizedBundleID(bundleID)
        excludedBundleIDs.removeAll { $0 == normalized }
        lastErrorMessage = nil
        lastSavedMessage = nil
    }

    /// Applies switches and exclusions without committing a numeric field still being edited.
    @discardableResult
    public func saveImmediateChanges() -> Bool {
        saveSettings(limits: nil)
    }

    private func saveSettings(limits: (count: Int, length: Int)?) -> Bool {
        do {
            try settingsService.update { settings in
                if let limits {
                    settings.maxHistoryCount = limits.count
                    settings.maxContentLength = limits.length
                }
                settings.launchAtLogin = launchAtLogin
                settings.recordSensitiveContent = recordSensitiveContent
                settings.enableSensitiveDetection = enableSensitiveDetection
                settings.defaultHotkey = defaultHotkey
                settings.pasteAfterSelection = pasteAfterSelection
                settings.showSourceApp = showSourceApp
                settings.excludedBundleIDs = excludedBundleIDs
            }
            lastErrorMessage = nil
            didSave?(settingsService.settings)
            lastSavedMessage = "更改已生效"
            return true
        } catch {
            let count = maxHistoryCountText, length = maxContentLengthText
            apply(settingsService.settings)
            maxHistoryCountText = count
            maxContentLengthText = length
            lastErrorMessage = "无法保存设置：\(String(describing: type(of: error)))"
            lastSavedMessage = nil
            return false
        }
    }

    public func reload() {
        apply(settingsService.settings)
        newExcludedBundleID = ""
        lastErrorMessage = nil
        lastSavedMessage = nil
    }

    @discardableResult
    public func save() -> Bool {
        guard let maxHistoryCount = positiveInteger(maxHistoryCountText) else {
            lastErrorMessage = "最多保留记录必须是正整数"
            lastSavedMessage = nil
            return false
        }

        guard let maxContentLength = positiveInteger(maxContentLengthText) else {
            lastErrorMessage = "单条文本长度上限必须是正整数"
            lastSavedMessage = nil
            return false
        }

        guard saveSettings(limits: (maxHistoryCount, maxContentLength)) else { return false }
        maxHistoryCountText = String(maxHistoryCount)
        maxContentLengthText = String(maxContentLength)
        return true
    }

    private func apply(_ settings: ForgeClipSettings) {
        maxHistoryCountText = "\(settings.maxHistoryCount)"
        maxContentLengthText = "\(settings.maxContentLength)"
        launchAtLogin = settings.launchAtLogin
        recordSensitiveContent = settings.recordSensitiveContent
        enableSensitiveDetection = settings.enableSensitiveDetection
        defaultHotkey = settings.defaultHotkey
        pasteAfterSelection = settings.pasteAfterSelection
        showSourceApp = settings.showSourceApp
        excludedBundleIDs = Self.normalizedBundleIDs(settings.excludedBundleIDs)
    }

    private func positiveInteger(_ value: String) -> Int? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let intValue = Int(trimmed), intValue > 0 else {
            return nil
        }
        return intValue
    }

    private static func normalizedBundleID(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func normalizedBundleIDs(_ values: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []

        for value in values {
            let normalized = normalizedBundleID(value)
            guard !normalized.isEmpty, !seen.contains(normalized) else {
                continue
            }
            seen.insert(normalized)
            result.append(normalized)
        }

        return result.sorted()
    }
}
