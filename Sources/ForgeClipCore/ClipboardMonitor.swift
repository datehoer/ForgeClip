import Foundation
import GRDB

public protocol PasteboardReading: AnyObject {
    var changeCount: Int { get }
    var isPrivate: Bool { get }
    var declaredSourceBundleID: String? { get }
    func stringContent() -> String?
    func imageContent() -> ClipboardImageContent?
}

public extension PasteboardReading {
    var isPrivate: Bool { false }
    var declaredSourceBundleID: String? { nil }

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

public enum ClipboardMonitorPollResult: Equatable, Sendable {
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
    private var lastSource: SourceApplication?
    private var excludedRevision: Int?
    private var pending: (copy: ClipboardSnapshot, attempts: Int)?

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

    /// Starting a new observation period must never read the previous clipboard payload.
    public func beginMonitoring() {
        pending = nil
        excludedRevision = nil
        lastSource = sourceApplicationProvider.currentSourceApplication()
        lastChangeCount = pasteboard.changeCount
    }

    public func endMonitoring() {
        pending = nil
        lastSource = nil
        lastChangeCount = nil
        excludedRevision = nil
    }

    /// An activation can arrive between two timer ticks. Quarantine the ambiguous revision only.
    public func applicationDidActivate(_ application: SourceApplication?) {
        if exclusionChecker.isExcluded(lastSource) || exclusionChecker.isExcluded(application) {
            excludedRevision = pasteboard.changeCount
        }
        lastSource = application
    }

    public func acknowledgeWrite(changeCount: Int) {
        lastChangeCount = changeCount
    }

    package func read(now: Date) -> ClipboardRead {
        guard let previous = lastChangeCount else {
            beginMonitoring()
            return .result(.initialized)
        }
        let source = sourceApplicationProvider.currentSourceApplication()
        if source != lastSource { applicationDidActivate(source) }
        let revision = pasteboard.changeCount
        guard revision != previous else { return .result(.unchanged) }
        lastChangeCount = revision

        guard excludedRevision != revision, !exclusionChecker.isExcluded(source) else {
            return .result(.excludedApp(source))
        }
        guard !pasteboard.isPrivate else { return .result(.skipped(.sensitiveContent)) }
        var origin = source
        if let id = pasteboard.declaredSourceBundleID, !id.isEmpty, id != source?.bundleID {
            origin = SourceApplication(bundleID: id)
            if exclusionChecker.isExcluded(origin) { return .result(.excludedApp(origin)) }
        }
        if origin == nil && sourceApplicationProvider is WorkspaceSourceApplicationProvider {
            return .result(.excludedApp(nil))
        }
        let payload: ClipboardSnapshot.Payload
        if let text = pasteboard.stringContent() {
            payload = .text(text)
        } else if let image = pasteboard.imageContent() {
            payload = .image(image)
        } else {
            return .result(.noText)
        }
        // Never attribute a replacement payload to the revision or source checked above.
        guard pasteboard.changeCount == revision, !pasteboard.isPrivate,
              sourceApplicationProvider.currentSourceApplication() == source, excludedRevision != revision
        else { return .result(.skipped(.sensitiveContent)) }
        return .copy(ClipboardSnapshot(revision: revision, source: origin, date: now, payload: payload))
    }

    public func poll(now: Date = Date()) throws -> ClipboardMonitorPollResult {
        let snapshot: ClipboardSnapshot
        let attempts = pending?.attempts ?? 0
        if let pending {
            snapshot = pending.copy
        } else {
            switch read(now: now) {
            case .result(let result): return result
            case .copy(let copy): snapshot = copy
            }
        }
        pending = nil
        do {
            return try snapshot.record(using: service)
        } catch {
            if isClipboardWriteConflict(error), attempts < 3 { pending = (snapshot, attempts + 1) }
            throw error
        }
    }
}

package func isClipboardWriteConflict(_ error: Error) -> Bool {
    guard let error = error as? DatabaseError else { return false }
    return error.resultCode == .SQLITE_BUSY || error.resultCode == .SQLITE_LOCKED
}

package enum ClipboardRead {
    case result(ClipboardMonitorPollResult)
    case copy(ClipboardSnapshot)
}

package struct ClipboardSnapshot: Sendable {
    enum Payload: Sendable { case text(String), image(ClipboardImageContent) }
    let revision: Int
    let source: SourceApplication?
    let date: Date
    let payload: Payload

    package func record(using service: ClipService) throws -> ClipboardMonitorPollResult {
        let result: ClipProcessingResult
        switch payload {
        case .text(let content):
            result = try service.record(content: content, sourceAppName: source?.name,
                                        sourceBundleID: source?.bundleID, now: date)
        case .image(let image):
            result = try service.record(image: image, sourceAppName: source?.name,
                                        sourceBundleID: source?.bundleID, now: date)
        }
        switch result {
        case .accepted(let item): return .recorded(item)
        case .skipped(let reason): return .skipped(reason)
        }
    }
}
