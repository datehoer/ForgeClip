# AppShell Timer Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a SwiftPM-buildable macOS menu bar app that starts ForgeClip clipboard monitoring with a 1 second background polling loop.

**Architecture:** Introduce `ForgeClipAppSupport` as a testable support library for timer-driven polling and bootstrap wiring, then keep `ForgeClipApp` as a thin SwiftUI `MenuBarExtra` executable. The app reuses the existing SQLite store, `ClipService`, and `ClipboardMonitor` so app and CLI write to the same history path.

**Tech Stack:** Swift 6.1, Swift Package Manager, Swift Testing, SwiftUI `MenuBarExtra`, Foundation `Timer`, AppKit, GRDB-backed ForgeClipCore storage.

---

## File Structure

- Modify `Package.swift`: add `ForgeClipAppSupport` target, `ForgeClipApp` executable target, and executable product.
- Create `Sources/ForgeClipAppSupport/ClipboardPollingRunner.swift`: testable polling runner, scheduler protocol, status model, and Foundation timer scheduler.
- Create `Sources/ForgeClipAppSupport/ForgeClipAppBootstrap.swift`: SQLite + monitor bootstrap factory.
- Create `Sources/ForgeClipApp/ForgeClipApp.swift`: SwiftUI app entry with `MenuBarExtra`.
- Create `Sources/ForgeClipApp/ForgeClipAppModel.swift`: launch-time app model that starts/stops monitoring.
- Create `Sources/ForgeClipApp/MenuBarContentView.swift`: menu bar status and control view.
- Create `Tests/ForgeClipCoreTests/ClipboardPollingRunnerTests.swift`: runner and bootstrap tests.

---

### Task 1: Add AppSupport Target And Polling Runner

**Files:**
- Modify: `Package.swift`
- Create: `Tests/ForgeClipCoreTests/ClipboardPollingRunnerTests.swift`
- Create: `Sources/ForgeClipAppSupport/ClipboardPollingRunner.swift`

- [ ] **Step 1: Write failing runner tests**

Create `Tests/ForgeClipCoreTests/ClipboardPollingRunnerTests.swift`:

```swift
import Foundation
import Testing
@testable import ForgeClipAppSupport
@testable import ForgeClipCore

struct ClipboardPollingRunnerTests {
    @Test func startSchedulesOneDefaultTimerAndDuplicateStartDoesNothing() throws {
        let fixture = makeFixture()

        fixture.runner.start()
        fixture.runner.start(interval: 0.25)

        #expect(fixture.scheduler.intervals == [1.0])
        #expect(fixture.runner.status.isRunning)
    }

    @Test func timerFirePollsMonitorAndRecordsAcceptedText() throws {
        let fixture = makeFixture()

        fixture.runner.start()
        fixture.scheduler.timers[0].fire()
        fixture.pasteboard.changeCount = 1
        fixture.pasteboard.content = "swift build"
        fixture.scheduler.timers[0].fire()

        #expect(fixture.runner.status.pollCount == 2)
        #expect(fixture.runner.status.recordedCount == 1)
        #expect(fixture.runner.status.lastResult == .recorded(.shell))
        #expect(try fixture.service.recent(limit: 10).map(\.content) == ["swift build"])
    }

    @Test func skippedResultsUpdateSanitizedCounters() throws {
        let fixture = makeFixture()

        fixture.runner.start()
        fixture.scheduler.timers[0].fire()
        fixture.pasteboard.changeCount = 1
        fixture.pasteboard.content = nil
        fixture.scheduler.timers[0].fire()
        fixture.pasteboard.changeCount = 2
        fixture.pasteboard.content = "token: <redacted>"
        fixture.scheduler.timers[0].fire()

        #expect(fixture.runner.status.pollCount == 3)
        #expect(fixture.runner.status.recordedCount == 0)
        #expect(fixture.runner.status.skippedCount == 2)
        #expect(fixture.runner.status.lastResult == .skipped(.sensitiveContent))
        #expect(try fixture.service.recent(limit: 10).isEmpty)
    }

    @Test func stopInvalidatesTimerAndMarksRunnerStopped() {
        let fixture = makeFixture()

        fixture.runner.start()
        fixture.runner.stop()

        #expect(fixture.scheduler.timers[0].invalidateCallCount == 1)
        #expect(!fixture.runner.status.isRunning)
    }

    private func makeFixture() -> PollingFixture {
        let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            sourceApplicationProvider: FixedSourceApplicationProvider(),
            exclusionChecker: FixedExclusionChecker(),
            service: service
        )
        let scheduler = ManualPollingScheduler()
        let runner = ClipboardPollingRunner(monitor: monitor, scheduler: scheduler)
        return PollingFixture(
            pasteboard: pasteboard,
            service: service,
            scheduler: scheduler,
            runner: runner
        )
    }
}

private struct PollingFixture {
    var pasteboard: FakePasteboardReader
    var service: ClipService
    var scheduler: ManualPollingScheduler
    var runner: ClipboardPollingRunner
}

private final class FakePasteboardReader: PasteboardReading {
    var changeCount: Int
    var content: String?

    init(changeCount: Int, content: String?) {
        self.changeCount = changeCount
        self.content = content
    }

    func stringContent() -> String? {
        content
    }
}

private struct FixedSourceApplicationProvider: SourceApplicationProviding {
    func currentSourceApplication() -> SourceApplication? {
        nil
    }
}

private struct FixedExclusionChecker: AppExclusionChecking {
    func isExcluded(_ application: SourceApplication?) -> Bool {
        false
    }
}

private final class ManualPollingScheduler: ClipboardPollingScheduling {
    private(set) var intervals: [TimeInterval] = []
    private(set) var timers: [ManualPollingTimer] = []

    func schedule(every interval: TimeInterval, _ action: @escaping () -> Void) -> PollingTimer {
        intervals.append(interval)
        let timer = ManualPollingTimer(action: action)
        timers.append(timer)
        return timer
    }
}

private final class ManualPollingTimer: PollingTimer {
    private let action: () -> Void
    private(set) var invalidateCallCount = 0

    init(action: @escaping () -> Void) {
        self.action = action
    }

    func fire() {
        action()
    }

    func invalidate() {
        invalidateCallCount += 1
    }
}
```

- [ ] **Step 2: Run test to verify RED**

Run:

```bash
swift test --filter ClipboardPollingRunnerTests
```

Expected: FAIL because `ForgeClipAppSupport`, `ClipboardPollingRunner`, `ClipboardPollingScheduling`, and `PollingTimer` do not exist.

- [ ] **Step 3: Add package target and minimal runner implementation**

Update `Package.swift` targets:

```swift
.target(name: "ForgeClipAppSupport", dependencies: ["ForgeClipCore"]),
.testTarget(
    name: "ForgeClipCoreTests",
    dependencies: ["ForgeClipCore", "ForgeClipAppSupport"]
)
```

Create `Sources/ForgeClipAppSupport/ClipboardPollingRunner.swift`:

```swift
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
    @Published public private(set) var status: ClipboardPollingStatus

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
        status.pollCount += 1
        status.lastErrorMessage = nil

        switch result {
        case .initialized:
            status.lastResult = .initialized
        case .unchanged:
            status.lastResult = .unchanged
        case .noText:
            status.skippedCount += 1
            status.lastResult = .noText
        case let .excludedApp(application):
            status.skippedCount += 1
            status.lastResult = .excludedApp(bundleID: application?.bundleID)
        case let .skipped(reason):
            status.skippedCount += 1
            status.lastResult = .skipped(reason)
        case let .recorded(item):
            status.recordedCount += 1
            status.lastResult = .recorded(item.contentType)
        }
    }
}

private final class ScheduledPollingTimer: PollingTimer {
    private let timer: Timer

    init(timer: Timer) {
        self.timer = timer
    }

    func invalidate() {
        timer.invalidate()
    }
}

public final class FoundationPollingScheduler: ClipboardPollingScheduling {
    public init() {}

    public func schedule(every interval: TimeInterval, _ action: @escaping () -> Void) -> PollingTimer {
        let timer = Timer(timeInterval: interval, repeats: true) { _ in
            action()
        }
        RunLoop.main.add(timer, forMode: .common)
        return ScheduledPollingTimer(timer: timer)
    }
}
```

- [ ] **Step 4: Run targeted tests**

Run:

```bash
swift test --filter ClipboardPollingRunnerTests
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Package.swift Sources/ForgeClipAppSupport/ClipboardPollingRunner.swift Tests/ForgeClipCoreTests/ClipboardPollingRunnerTests.swift
git commit -m "feat: add app polling runner"
```

---

### Task 2: Add App Bootstrap Wiring

**Files:**
- Create: `Sources/ForgeClipAppSupport/ForgeClipAppBootstrap.swift`
- Modify: `Tests/ForgeClipCoreTests/ClipboardPollingRunnerTests.swift`

- [ ] **Step 1: Write failing bootstrap tests**

Append these tests to `ClipboardPollingRunnerTests`:

```swift
@Test func bootstrapUsesDatabasePathEnvironmentOverride() throws {
    let path = FileManager.default.temporaryDirectory
        .appendingPathComponent("ForgeClipAppBootstrap-\(UUID().uuidString)")
        .appendingPathComponent("forgeclip.sqlite")
        .path

    let resolved = try ForgeClipAppBootstrap.databasePath(
        environment: ["FORGECLIP_DATABASE_PATH": path]
    )

    #expect(resolved == path)
}

@Test func bootstrapCreatesPollingRunnerWithSQLiteStore() throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("ForgeClipAppBootstrap-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let path = directory.appendingPathComponent("forgeclip.sqlite").path
    let scheduler = ManualPollingScheduler()

    let runner = try ForgeClipAppBootstrap.makePollingRunner(
        databasePath: path,
        scheduler: scheduler
    )

    runner.start()

    #expect(scheduler.intervals == [1.0])
    #expect(runner.status.isRunning)
}
```

- [ ] **Step 2: Run test to verify RED**

Run:

```bash
swift test --filter ClipboardPollingRunnerTests/bootstrap
```

Expected: FAIL because `ForgeClipAppBootstrap` does not exist.

- [ ] **Step 3: Implement bootstrap factory**

Create `Sources/ForgeClipAppSupport/ForgeClipAppBootstrap.swift`:

```swift
import Foundation
import ForgeClipCore

public enum ForgeClipAppBootstrap {
    public static func databasePath(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) throws -> String {
        if let override = environment["FORGECLIP_DATABASE_PATH"]?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !override.isEmpty {
            return override
        }

        return try ForgeClipDatabase.defaultDatabasePath()
    }

    public static func makePollingRunner(
        databasePath: String,
        scheduler: ClipboardPollingScheduling = FoundationPollingScheduler()
    ) throws -> ClipboardPollingRunner {
        let store = try SQLiteClipStore(path: databasePath)
        let service = ClipService(store: store, processor: ClipProcessor())
        let monitor = ClipboardMonitor(
            pasteboard: SystemPasteboardReader(),
            sourceApplicationProvider: WorkspaceSourceApplicationProvider(),
            exclusionChecker: StaticAppExclusionChecker(),
            service: service
        )

        return ClipboardPollingRunner(monitor: monitor, scheduler: scheduler)
    }
}
```

- [ ] **Step 4: Run targeted tests**

Run:

```bash
swift test --filter ClipboardPollingRunnerTests
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipAppSupport/ForgeClipAppBootstrap.swift Tests/ForgeClipCoreTests/ClipboardPollingRunnerTests.swift
git commit -m "feat: add app bootstrap wiring"
```

---

### Task 3: Add SwiftUI Menu Bar Executable

**Files:**
- Modify: `Package.swift`
- Create: `Sources/ForgeClipApp/ForgeClipApp.swift`
- Create: `Sources/ForgeClipApp/ForgeClipAppModel.swift`
- Create: `Sources/ForgeClipApp/MenuBarContentView.swift`

- [ ] **Step 1: Add app executable target and files**

Update `Package.swift` products:

```swift
.executable(name: "ForgeClipApp", targets: ["ForgeClipApp"])
```

Update `Package.swift` targets:

```swift
.executableTarget(
    name: "ForgeClipApp",
    dependencies: ["ForgeClipCore", "ForgeClipAppSupport"]
)
```

Create `Sources/ForgeClipApp/ForgeClipApp.swift`:

```swift
import SwiftUI

@main
struct ForgeClipMenuBarApp: App {
    @StateObject private var model = ForgeClipAppModel()

    var body: some Scene {
        MenuBarExtra("ForgeClip", systemImage: "doc.on.clipboard") {
            MenuBarContentView(model: model)
        }
        .menuBarExtraStyle(.menu)
    }
}
```

Create `Sources/ForgeClipApp/ForgeClipAppModel.swift`:

```swift
import AppKit
import Combine
import Foundation
import ForgeClipAppSupport

@MainActor
final class ForgeClipAppModel: ObservableObject {
    @Published private(set) var runner: ClipboardPollingRunner?
    @Published private(set) var databasePath: String = ""
    @Published private(set) var startupError: String?

    private let pollInterval: TimeInterval = 1.0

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

    private func startAtLaunch() {
        do {
            let resolvedPath = try ForgeClipAppBootstrap.databasePath()
            let pollingRunner = try ForgeClipAppBootstrap.makePollingRunner(databasePath: resolvedPath)
            databasePath = resolvedPath
            runner = pollingRunner
            pollingRunner.start(interval: pollInterval)
        } catch {
            startupError = "Unable to start monitoring: \(String(describing: type(of: error)))"
        }
    }
}
```

Create `Sources/ForgeClipApp/MenuBarContentView.swift`:

```swift
import SwiftUI
import ForgeClipAppSupport

struct MenuBarContentView: View {
    @ObservedObject var model: ForgeClipAppModel

    var body: some View {
        if let runner = model.runner {
            MonitoringMenuView(
                runner: runner,
                databasePath: model.databasePath,
                startAction: model.startMonitoring,
                stopAction: model.stopMonitoring,
                quitAction: model.quit
            )
        } else {
            Text("ForgeClip")
            Text(model.startupError ?? "Monitoring unavailable")
            Divider()
            Button("Quit ForgeClip", action: model.quit)
        }
    }
}

private struct MonitoringMenuView: View {
    @ObservedObject var runner: ClipboardPollingRunner
    var databasePath: String
    var startAction: () -> Void
    var stopAction: () -> Void
    var quitAction: () -> Void

    var body: some View {
        Text(runner.status.isRunning ? "Monitoring" : "Paused")
        Text("Polls: \(runner.status.pollCount)")
        Text("Recorded: \(runner.status.recordedCount)")
        Text("Skipped: \(runner.status.skippedCount)")

        if let error = runner.status.lastErrorMessage {
            Text("Last error: \(error)")
        }

        Divider()

        Button("Start Monitoring", action: startAction)
            .disabled(runner.status.isRunning)
        Button("Stop Monitoring", action: stopAction)
            .disabled(!runner.status.isRunning)

        Divider()

        Text(databasePath)
        Button("Quit ForgeClip", action: quitAction)
    }
}
```

- [ ] **Step 2: Build app product**

Run:

```bash
swift build --product ForgeClipApp
```

Expected: PASS and creates `.build/debug/ForgeClipApp`.

- [ ] **Step 3: Run full tests**

Run:

```bash
swift test
```

Expected: PASS.

- [ ] **Step 4: Commit**

```bash
git add Package.swift Sources/ForgeClipApp/ForgeClipApp.swift Sources/ForgeClipApp/ForgeClipAppModel.swift Sources/ForgeClipApp/MenuBarContentView.swift
git commit -m "feat: add menu bar app shell"
```

---

### Task 4: Full Validation And Integration

**Files:**
- Modify only if validation reveals a defect.

- [ ] **Step 1: Run full test suite**

Run:

```bash
swift test
```

Expected: PASS.

- [ ] **Step 2: Run full package build**

Run:

```bash
swift build
```

Expected: PASS.

- [ ] **Step 3: Run app product build**

Run:

```bash
swift build --product ForgeClipApp
```

Expected: PASS.

- [ ] **Step 4: Inspect git status**

Run:

```bash
git status --short
```

Expected: no uncommitted source changes.

- [ ] **Step 5: Merge into main after verification**

Run from `<project-root>`:

```bash
git merge --no-ff feature/app-shell-timer
```

Expected: Merge succeeds without conflicts.

---

## Self-Review

- Spec coverage: SwiftPM executable, SwiftUI `MenuBarExtra`, 1 second timer polling, SQLite-backed monitor bootstrap, and sanitized status are covered.
- Deferred scope: global hotkey, floating history panel, launch-at-login, settings persistence, paste simulation, packaging, signing, and notarization remain out of this slice.
- Placeholder scan: no unfinished placeholder markers.
- Type consistency: `ClipboardPollingRunner`, `ClipboardPollingScheduling`, `PollingTimer`, `ClipboardPollingStatus`, and `ForgeClipAppBootstrap` are defined before use.
