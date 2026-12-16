import Foundation

public protocol PasteboardReading: AnyObject {
    var changeCount: Int { get }
    func stringContent() -> String?
    func imageContent() -> ClipboardImageContent?
}

public extension PasteboardReading {
    func imageContent() -> ClipboardImageContent? {
        nil
    }
}

public protocol SourceApplicationProviding {
    func currentSourceApplication() -> SourceApplication?
}

public protocol AppExclusionChecking {
    func isExcluded(_ application: SourceApplication?) -> Bool
}

public struct StaticAppExclusionChecker: AppExclusionChecking {
    public static let defaultBundleIDs: Set<String> = [
        "com.1password.1password",
        "com.agilebits.onepassword7",
        "com.bitwarden.desktop",
        "org.keepassxc.keepassxc",
        "com.apple.Passwords",
        "com.apple.keychainaccess",
        "com.apple.loginwindow"
    ]

    public static let defaultAppNames: Set<String> = [
        "1password",
        "bitwarden",
        "keepassxc",
        "passwords",
        "keychain access",
        "loginwindow"
    ]

    private let bundleIDs: Set<String>
    private let appNames: Set<String>

    public init(
        bundleIDs: Set<String> = Self.defaultBundleIDs,
        appNames: Set<String> = Self.defaultAppNames
    ) {
        self.bundleIDs = Set(bundleIDs.map { $0.lowercased() })
        self.appNames = Set(appNames.map { $0.lowercased() })
    }

    public func isExcluded(_ application: SourceApplication?) -> Bool {
        guard let application else {
            return false
        }

        if let bundleID = application.bundleID?.lowercased(), bundleIDs.contains(bundleID) {
            return true
        }

        if let name = application.name?.lowercased(), appNames.contains(name) {
            return true
        }

        return false
    }
}

public enum ClipboardMonitorPollResult: Equatable {
    case initialized
    case unchanged
    case noText
    case excludedApp(SourceApplication?)
    case skipped(ClipSkipReason)
    case recorded(ClipItem)
}

public final class ClipboardMonitor {
    private let pasteboard: PasteboardReading
    private let sourceApplicationProvider: SourceApplicationProviding
    private let exclusionChecker: AppExclusionChecking
    private let service: ClipService
    private var lastChangeCount: Int?

    public init(
        pasteboard: PasteboardReading,
        sourceApplicationProvider: SourceApplicationProviding,
        exclusionChecker: AppExclusionChecking,
        service: ClipService
    ) {
        self.pasteboard = pasteboard
        self.sourceApplicationProvider = sourceApplicationProvider
        self.exclusionChecker = exclusionChecker
        self.service = service
    }

    /// Consume only the revision just written by our capture pipeline. The next external
    /// change is still observed even when it arrives before the next timer tick.
    public func acknowledgeWrite(changeCount: Int) {
        lastChangeCount = changeCount
    }

    public func poll(now: Date = Date()) throws -> ClipboardMonitorPollResult {
        let currentChangeCount = pasteboard.changeCount

        guard let previousChangeCount = lastChangeCount else {
            lastChangeCount = currentChangeCount
            return .initialized
        }

        guard currentChangeCount != previousChangeCount else {
            return .unchanged
        }

        lastChangeCount = currentChangeCount

        let content = pasteboard.stringContent()
        let image = content == nil ? pasteboard.imageContent() : nil

        guard content != nil || image != nil else {
            return .noText
        }

        let sourceApplication = sourceApplicationProvider.currentSourceApplication()
        guard !exclusionChecker.isExcluded(sourceApplication) else {
            return .excludedApp(sourceApplication)
        }

        let result: ClipProcessingResult
        if let content {
            result = try service.record(
                content: content,
                sourceAppName: sourceApplication?.name,
                sourceBundleID: sourceApplication?.bundleID,
                now: now
            )
        } else if let image {
            result = try service.record(
                image: image,
                sourceAppName: sourceApplication?.name,
                sourceBundleID: sourceApplication?.bundleID,
                now: now
            )
        } else {
            return .noText
        }

        switch result {
        case let .accepted(item):
            return .recorded(item)
        case let .skipped(reason):
            return .skipped(reason)
        }
    }
}
