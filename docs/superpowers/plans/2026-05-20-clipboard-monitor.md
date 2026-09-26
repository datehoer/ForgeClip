# ClipboardMonitor Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the testable text clipboard polling core that records new pasteboard text while respecting source-app exclusions and existing sensitive-content skips.

**Architecture:** Keep the monitor in `ForgeClipCore` behind protocol dependencies so tests use fakes and the future SwiftUI app can inject AppKit adapters. The first poll establishes a baseline; subsequent `changeCount` advances flow through exclusion checks and `ClipService.record(...)`.

**Tech Stack:** Swift 6.1, Swift Package Manager, Swift Testing, Foundation, AppKit, GRDB-backed storage through the existing `ClipService`.

---

## File Structure

- Create `Sources/ForgeClipCore/SourceApplication.swift`: source app value model.
- Create `Sources/ForgeClipCore/ClipboardMonitor.swift`: protocols, static exclusion checker, poll result enum, and monitor state machine.
- Create `Sources/ForgeClipCore/SystemClipboardAdapters.swift`: AppKit adapters for `NSPasteboard` and `NSWorkspace`.
- Create `Tests/ForgeClipCoreTests/ClipboardMonitorTests.swift`: faked pasteboard/source/exclusion tests.

---

### Task 1: Add Monitor Baseline And Recording Behavior

**Files:**
- Create: `Sources/ForgeClipCore/SourceApplication.swift`
- Create: `Sources/ForgeClipCore/ClipboardMonitor.swift`
- Create: `Tests/ForgeClipCoreTests/ClipboardMonitorTests.swift`

- [ ] **Step 1: Write failing tests for baseline and recording**

Create `Tests/ForgeClipCoreTests/ClipboardMonitorTests.swift` with these initial tests and fakes:

```swift
import Foundation
import Testing
@testable import ForgeClipCore

struct ClipboardMonitorTests {
    @Test func firstPollEstablishesBaselineWithoutRecordingStaleClipboard() throws {
        let pasteboard = FakePasteboardReader(changeCount: 10, content: "stale text")
        let store = InMemoryClipStore()
        let service = ClipService(store: store, processor: ClipProcessor())
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            sourceApplicationProvider: FixedSourceApplicationProvider(),
            exclusionChecker: FixedExclusionChecker(),
            service: service
        )

        let result = try monitor.poll(now: Date(timeIntervalSince1970: 100))

        #expect(result == .initialized)
        #expect(try service.recent(limit: 10).isEmpty)
    }

    @Test func advancingChangeCountRecordsText() throws {
        let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            sourceApplicationProvider: FixedSourceApplicationProvider(),
            exclusionChecker: FixedExclusionChecker(),
            service: service
        )

        _ = try monitor.poll(now: Date(timeIntervalSince1970: 100))
        pasteboard.changeCount = 1
        pasteboard.content = "hello from clipboard"

        let result = try monitor.poll(now: Date(timeIntervalSince1970: 200))

        guard case let .recorded(item) = result else {
            Issue.record("Expected recorded item, got \(result)")
            return
        }
        #expect(item.content == "hello from clipboard")
        #expect(item.lastCopiedAt == Date(timeIntervalSince1970: 200))
        #expect(try service.recent(limit: 10).map(\.content) == ["hello from clipboard"])
    }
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
    var application: SourceApplication?

    init(application: SourceApplication? = nil) {
        self.application = application
    }

    func currentSourceApplication() -> SourceApplication? {
        application
    }
}

private struct FixedExclusionChecker: AppExclusionChecking {
    var excluded = false

    func isExcluded(_ application: SourceApplication?) -> Bool {
        excluded
    }
}
```

- [ ] **Step 2: Run tests to verify RED**

Run:

```bash
swift test --filter ClipboardMonitorTests
```

Expected: FAIL because `ClipboardMonitor`, `PasteboardReading`, `SourceApplicationProviding`, `AppExclusionChecking`, and `SourceApplication` do not exist.

- [ ] **Step 3: Implement minimal baseline and recording code**

Create `Sources/ForgeClipCore/SourceApplication.swift`:

```swift
import Foundation

public struct SourceApplication: Equatable {
    public var name: String?
    public var bundleID: String?

    public init(name: String? = nil, bundleID: String? = nil) {
        self.name = name
        self.bundleID = bundleID
    }
}
```

Create `Sources/ForgeClipCore/ClipboardMonitor.swift` with the minimal protocols, result enum, and state machine:

```swift
import Foundation

public protocol PasteboardReading: AnyObject {
    var changeCount: Int { get }
    func stringContent() -> String?
}

public protocol SourceApplicationProviding {
    func currentSourceApplication() -> SourceApplication?
}

public protocol AppExclusionChecking {
    func isExcluded(_ application: SourceApplication?) -> Bool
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

        guard let content = pasteboard.stringContent() else {
            return .noText
        }

        let sourceApplication = sourceApplicationProvider.currentSourceApplication()
        guard !exclusionChecker.isExcluded(sourceApplication) else {
            return .excludedApp(sourceApplication)
        }

        switch try service.record(
            content: content,
            sourceAppName: sourceApplication?.name,
            sourceBundleID: sourceApplication?.bundleID,
            now: now
        ) {
        case let .accepted(item):
            return .recorded(item)
        case let .skipped(reason):
            return .skipped(reason)
        }
    }
}
```

- [ ] **Step 4: Run targeted tests**

Run:

```bash
swift test --filter ClipboardMonitorTests
```

Expected: PASS for the two initial tests.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipCore/SourceApplication.swift Sources/ForgeClipCore/ClipboardMonitor.swift Tests/ForgeClipCoreTests/ClipboardMonitorTests.swift
git commit -m "feat: add clipboard monitor core"
```

---

### Task 2: Add Skip, Exclusion, And Source Metadata Coverage

**Files:**
- Modify: `Sources/ForgeClipCore/ClipboardMonitor.swift`
- Modify: `Tests/ForgeClipCoreTests/ClipboardMonitorTests.swift`

- [ ] **Step 1: Add failing behavior tests**

Append tests to `ClipboardMonitorTests`:

```swift
@Test func unchangedChangeCountDoesNotRecordAgain() throws {
    let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
    let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
    let monitor = ClipboardMonitor(
        pasteboard: pasteboard,
        sourceApplicationProvider: FixedSourceApplicationProvider(),
        exclusionChecker: FixedExclusionChecker(),
        service: service
    )

    _ = try monitor.poll()
    pasteboard.changeCount = 1
    pasteboard.content = "same item"
    _ = try monitor.poll()

    let result = try monitor.poll()

    #expect(result == .unchanged)
    #expect(try service.recent(limit: 10).count == 1)
}

@Test func noTextChangeIsSkippedAndNotRetried() throws {
    let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
    let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
    let monitor = ClipboardMonitor(
        pasteboard: pasteboard,
        sourceApplicationProvider: FixedSourceApplicationProvider(),
        exclusionChecker: FixedExclusionChecker(),
        service: service
    )

    _ = try monitor.poll()
    pasteboard.changeCount = 1

    #expect(try monitor.poll() == .noText)
    #expect(try monitor.poll() == .unchanged)
    #expect(try service.recent(limit: 10).isEmpty)
}

@Test func excludedSourceAppDoesNotEnterHistory() throws {
    let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
    let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
    let application = SourceApplication(name: "Keychain Access", bundleID: "com.apple.keychainaccess")
    let monitor = ClipboardMonitor(
        pasteboard: pasteboard,
        sourceApplicationProvider: FixedSourceApplicationProvider(application: application),
        exclusionChecker: FixedExclusionChecker(excluded: true),
        service: service
    )

    _ = try monitor.poll()
    pasteboard.changeCount = 1
    pasteboard.content = "sanitized excluded text"

    #expect(try monitor.poll() == .excludedApp(application))
    #expect(try service.recent(limit: 10).isEmpty)
}

@Test func processorSkipIsSurfacedAndNotPersisted() throws {
    let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
    let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
    let monitor = ClipboardMonitor(
        pasteboard: pasteboard,
        sourceApplicationProvider: FixedSourceApplicationProvider(),
        exclusionChecker: FixedExclusionChecker(),
        service: service
    )

    _ = try monitor.poll()
    pasteboard.changeCount = 1
    pasteboard.content = "token: <redacted>"

    #expect(try monitor.poll() == .skipped(.sensitiveContent))
    #expect(try service.recent(limit: 10).isEmpty)
}

@Test func recordedClipPreservesSourceApplicationMetadata() throws {
    let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
    let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
    let monitor = ClipboardMonitor(
        pasteboard: pasteboard,
        sourceApplicationProvider: FixedSourceApplicationProvider(
            application: SourceApplication(name: "Terminal", bundleID: "com.apple.Terminal")
        ),
        exclusionChecker: FixedExclusionChecker(),
        service: service
    )

    _ = try monitor.poll()
    pasteboard.changeCount = 1
    pasteboard.content = "swift test"

    guard case let .recorded(item) = try monitor.poll() else {
        Issue.record("Expected recorded item")
        return
    }
    #expect(item.sourceAppName == "Terminal")
    #expect(item.sourceBundleID == "com.apple.Terminal")
}
```

- [ ] **Step 2: Run tests to verify RED or existing partial GREEN**

Run:

```bash
swift test --filter ClipboardMonitorTests
```

Expected: If Task 1 implementation already handles the behavior, tests may pass. If not, failures identify the missing poll branch.

- [ ] **Step 3: Adjust monitor behavior if any test fails**

Keep the Task 1 state machine, ensuring it updates `lastChangeCount` before returning `.noText`, `.excludedApp`, or `.skipped(...)`.

- [ ] **Step 4: Run targeted tests**

Run:

```bash
swift test --filter ClipboardMonitorTests
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipCore/ClipboardMonitor.swift Tests/ForgeClipCoreTests/ClipboardMonitorTests.swift
git commit -m "test: cover clipboard monitor skip behavior"
```

---

### Task 3: Add Static Exclusion Defaults And AppKit Adapters

**Files:**
- Modify: `Sources/ForgeClipCore/ClipboardMonitor.swift`
- Create: `Sources/ForgeClipCore/SystemClipboardAdapters.swift`
- Modify: `Tests/ForgeClipCoreTests/ClipboardMonitorTests.swift`

- [ ] **Step 1: Add failing default exclusion tests**

Append tests to `ClipboardMonitorTests`:

```swift
@Test func staticExclusionCheckerBlocksDefaultSensitiveApps() {
    let checker = StaticAppExclusionChecker()

    #expect(checker.isExcluded(SourceApplication(name: "1Password", bundleID: "com.1password.1password")))
    #expect(checker.isExcluded(SourceApplication(name: "Bitwarden", bundleID: "com.bitwarden.desktop")))
    #expect(checker.isExcluded(SourceApplication(name: "KeePassXC", bundleID: "org.keepassxc.keepassxc")))
    #expect(checker.isExcluded(SourceApplication(name: "Keychain Access", bundleID: "com.apple.keychainaccess")))
    #expect(checker.isExcluded(SourceApplication(name: "loginwindow", bundleID: "com.apple.loginwindow")))
    #expect(!checker.isExcluded(SourceApplication(name: "Terminal", bundleID: "com.apple.Terminal")))
    #expect(!checker.isExcluded(nil))
}
```

- [ ] **Step 2: Run tests to verify RED**

Run:

```bash
swift test --filter ClipboardMonitorTests/staticExclusionCheckerBlocksDefaultSensitiveApps
```

Expected: FAIL because `StaticAppExclusionChecker` does not exist.

- [ ] **Step 3: Implement static exclusion checker**

Add to `ClipboardMonitor.swift`:

```swift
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
```

- [ ] **Step 4: Add AppKit adapters**

Create `Sources/ForgeClipCore/SystemClipboardAdapters.swift`:

```swift
#if canImport(AppKit)
import AppKit
import Foundation

public final class SystemPasteboardReader: PasteboardReading {
    private let pasteboard: NSPasteboard

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    public var changeCount: Int {
        pasteboard.changeCount
    }

    public func stringContent() -> String? {
        pasteboard.string(forType: .string)
    }
}

public struct WorkspaceSourceApplicationProvider: SourceApplicationProviding {
    public init() {}

    public func currentSourceApplication() -> SourceApplication? {
        guard let application = NSWorkspace.shared.frontmostApplication else {
            return nil
        }

        return SourceApplication(
            name: application.localizedName,
            bundleID: application.bundleIdentifier
        )
    }
}
#endif
```

- [ ] **Step 5: Run targeted tests and build**

Run:

```bash
swift test --filter ClipboardMonitorTests
swift build
```

Expected: PASS, including compilation of AppKit adapters on macOS.

- [ ] **Step 6: Commit**

```bash
git add Sources/ForgeClipCore/ClipboardMonitor.swift Sources/ForgeClipCore/SystemClipboardAdapters.swift Tests/ForgeClipCoreTests/ClipboardMonitorTests.swift
git commit -m "feat: add system clipboard adapters"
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

Expected: PASS with all tests green.

- [ ] **Step 2: Run build**

Run:

```bash
swift build
```

Expected: PASS.

- [ ] **Step 3: Inspect git status and commit docs if needed**

Run:

```bash
git status --short
```

If the design and plan docs have not already been committed, commit them:

```bash
git add docs/superpowers/specs/2026-05-20-clipboard-monitor-design.md docs/superpowers/plans/2026-05-20-clipboard-monitor.md
git commit -m "docs: plan clipboard monitor slice"
```

- [ ] **Step 4: Merge into main after verification**

Run from the main worktree:

```bash
git merge --no-ff feature/clipboard-monitor
```

Expected: Merge succeeds without conflicts.

---

## Self-Review

- Spec coverage: PRD 9.1 text pasteboard polling is covered by `ClipboardMonitor`; PRD 9.8 default excluded apps are covered by `StaticAppExclusionChecker`; PRD 9.9 sensitive keyword skip is covered through existing `ClipProcessor`.
- Deferred scope: SwiftUI timer wiring, settings-backed app exclusion persistence, panel UI, and paste simulation remain out of this slice.
- Placeholder scan: no unfinished placeholder markers.
- Type consistency: tests and implementation use `ClipboardMonitorPollResult`, `SourceApplication`, `PasteboardReading`, `SourceApplicationProviding`, and `AppExclusionChecking` consistently.
