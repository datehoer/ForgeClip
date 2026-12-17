import AppKit
@preconcurrency import Combine
import Foundation
import ForgeClipCore

public protocol PollingTimer: AnyObject {
    func invalidate()
}

public protocol ClipboardPollingScheduling: AnyObject {
    @discardableResult
    func schedule(every interval: TimeInterval, _ action: @escaping () -> Void) -> PollingTimer
}

public enum ClipboardPollingResultKind: Equatable {
    case none
    case initialized
    case unchanged
    case noText
    case excludedApp(bundleID: String?)
    case skipped(ClipSkipReason)
    case recorded(ClipContentType)
}

public struct ClipboardPollingStatus: Equatable {
    public var isRunning: Bool
    public var pollCount: Int
    public var recordedCount: Int
    public var skippedCount: Int
    public var lastResult: ClipboardPollingResultKind
    public var lastErrorMessage: String?

    public init(
        isRunning: Bool = false,
        pollCount: Int = 0,
        recordedCount: Int = 0,
        skippedCount: Int = 0,
        lastResult: ClipboardPollingResultKind = .none,
        lastErrorMessage: String? = nil
    ) {
        self.isRunning = isRunning
        self.pollCount = pollCount
        self.recordedCount = recordedCount
        self.skippedCount = skippedCount
        self.lastResult = lastResult
        self.lastErrorMessage = lastErrorMessage
    }
}

private actor ClipboardWriter {
    private let path: String
    private var storage: ClipStorage?

    init(path: String) { self.path = path }

    func write(_ copy: ClipboardSnapshot, settings: ForgeClipSettings) async throws -> ClipboardMonitorPollResult {
        var retries = 0
        while true {
            try Task.checkCancellation()
            do {
                // Let the task wait between attempts. A blocking SQLite busy timeout can
                // otherwise resume a cancelled write when the user pauses monitoring.
                let database = try storage ?? ClipStorage(path: path, busyTimeout: 0)
                storage = database
                try Task.checkCancellation()
                return try copy.record(using: database.service(settingsProvider: { settings }))
            } catch {
                guard isClipboardWriteConflict(error), retries < 3 else { throw error }
                retries += 1
                try await Task.sleep(for: .milliseconds(75 * retries))
            }
        }
    }
}

@MainActor
public final class ClipboardPollingRunner: NSObject, @preconcurrency ObservableObject {
    // SwiftUI only presents running state, totals and errors. Keep the diagnostic
    // poll count accurate without invalidating every idle menu and history view.
    public let objectWillChange = ObservableObjectPublisher()
    public private(set) var status: ClipboardPollingStatus {
        willSet {
            if newValue.isRunning != status.isRunning || newValue.recordedCount != status.recordedCount ||
                newValue.skippedCount != status.skippedCount || newValue.lastErrorMessage != status.lastErrorMessage {
                objectWillChange.send()
            }
        }
    }

    private let monitor: ClipboardMonitor
    private let scheduler: ClipboardPollingScheduling
    private var timer: PollingTimer?
    private let writer: ClipboardWriter?
    private let settings: () -> ForgeClipSettings
    private var writes: [UUID: Task<Void, Never>] = [:]
    private var lastWrite: Task<Void, Never>?
    public private(set) var session = UUID()

    public init(
        monitor: ClipboardMonitor,
        scheduler: ClipboardPollingScheduling,
        status: ClipboardPollingStatus = ClipboardPollingStatus(),
        databasePath: String? = nil,
        settings: @escaping () -> ForgeClipSettings = { .defaults }
    ) {
        self.monitor = monitor
        self.scheduler = scheduler
        self.status = status
        self.writer = databasePath.map(ClipboardWriter.init)
        self.settings = settings
        super.init()
    }

    public func start(interval: TimeInterval = 1.0) {
        guard timer == nil else {
            return
        }

        monitor.beginMonitoring()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(didActivate(_:)),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        status.isRunning = true
        timer = scheduler.schedule(every: interval) { [weak self] in
            self?.poll()
        }
    }

    @objc private func didActivate(_ note: Notification) {
        guard status.isRunning,
              let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        monitor.applicationDidActivate(SourceApplication(name: app.localizedName, bundleID: app.bundleIdentifier))
    }

    public func stop() {
        session = UUID()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        writes.values.forEach { $0.cancel() }
        writes.removeAll()
        lastWrite = nil
        monitor.endMonitoring()
        timer?.invalidate()
        timer = nil
        status.isRunning = false
    }

    public func recordedCapture() {
        var next = status
        next.recordedCount += 1
        next.lastResult = .recorded(.image)
        status = next
    }

    public func acknowledgeWrite(changeCount: Int) {
        monitor.acknowledgeWrite(changeCount: changeCount)
    }

    @discardableResult
    public func poll(now: Date = Date()) -> ClipboardPollingStatus {
        guard status.isRunning else { return status }
        if let writer {
            switch monitor.read(now: now) {
            case .result(let result): apply(result)
            case .copy(let copy):
                let id = UUID()
                let previous = lastWrite
                let current = settings()
                let task = Task { [weak self] in
                    await previous?.value
                    defer { self?.writes[id] = nil }
                    guard !Task.isCancelled else { return }
                    do {
                        let result = try await writer.write(copy, settings: current)
                        if !Task.isCancelled { self?.apply(result) }
                    } catch {
                        if !Task.isCancelled { self?.report(error) }
                    }
                }
                lastWrite = task
                writes[id] = task
            }
        } else {
            do { apply(try monitor.poll(now: now)) }
            catch { report(error) }
        }
        return status
    }

    private func report(_ error: Error) {
        status.pollCount += 1
        status.lastErrorMessage = String(describing: type(of: error))
    }

    private func apply(_ result: ClipboardMonitorPollResult) {
        var next = status
        next.pollCount += 1
        next.lastErrorMessage = nil

        switch result {
        case .initialized:
            next.lastResult = .initialized
        case .unchanged:
            next.lastResult = .unchanged
        case .noText:
            next.skippedCount += 1
            next.lastResult = .noText
        case let .excludedApp(application):
            next.skippedCount += 1
            next.lastResult = .excludedApp(bundleID: application?.bundleID)
        case let .skipped(reason):
            next.skippedCount += 1
            next.lastResult = .skipped(reason)
        case let .recorded(item):
            next.recordedCount += 1
            next.lastResult = .recorded(item.contentType)
        }
        status = next
    }
}

private final class ScheduledPollingTimer: NSObject, PollingTimer {
    private let action: () -> Void
    private var timer: Timer?

    init(interval: TimeInterval, action: @escaping () -> Void) {
        self.action = action
        super.init()
        let timer = Timer(
            timeInterval: interval,
            target: self,
            selector: #selector(fire),
            userInfo: nil,
            repeats: true
        )
        timer.tolerance = interval * 0.1
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    @objc private func fire() {
        action()
    }

    func invalidate() {
        timer?.invalidate()
        timer = nil
    }
}

public final class FoundationPollingScheduler: ClipboardPollingScheduling {
    public init() {}

    public func schedule(every interval: TimeInterval, _ action: @escaping () -> Void) -> PollingTimer {
        ScheduledPollingTimer(interval: interval, action: action)
    }
}
