import Combine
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

public final class ClipboardPollingRunner: ObservableObject {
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

    public init(
        monitor: ClipboardMonitor,
        scheduler: ClipboardPollingScheduling,
        status: ClipboardPollingStatus = ClipboardPollingStatus()
    ) {
        self.monitor = monitor
        self.scheduler = scheduler
        self.status = status
    }

    public func start(interval: TimeInterval = 1.0) {
        guard timer == nil else {
            return
        }

        status.isRunning = true
        timer = scheduler.schedule(every: interval) { [weak self] in
            self?.poll()
        }
    }

    public func stop() {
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
        do {
            let result = try monitor.poll(now: now)
            apply(result)
        } catch {
            status.pollCount += 1
            status.lastErrorMessage = String(describing: type(of: error))
        }
        return status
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
