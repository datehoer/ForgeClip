# History Menu Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a menu bar history surface that lists recent/searchable text clips and lets the user paste selected clips through the existing paste core.

**Architecture:** Keep history presentation logic in `ForgeClipAppSupport` as `HistoryMenuModel`, backed by `ClipService` and `PasteService`. Bootstrap the app with one shared SQLite-backed `ClipService` so monitoring, menu search, and paste metadata update the same database, then render a compact SwiftUI `MenuBarExtra` window.

**Tech Stack:** Swift 6.1, Swift Package Manager, Swift Testing, SwiftUI, Combine, AppKit menu bar app, existing SQLite/GRDB storage and paste adapters.

---

## File Structure

- Create `Sources/ForgeClipAppSupport/HistoryMenuModel.swift`: SwiftUI-facing history item mapping, search state, refresh, paste actions, sanitized errors.
- Modify `Sources/ForgeClipAppSupport/ForgeClipAppBootstrap.swift`: add `ForgeClipAppServices` and `makeAppServices(...)` using shared `ClipService`.
- Modify `Sources/ForgeClipApp/ForgeClipAppModel.swift`: hold `HistoryMenuModel` alongside `ClipboardPollingRunner`.
- Modify `Sources/ForgeClipApp/MenuBarContentView.swift`: render search field, clip rows, paste buttons, and monitoring footer.
- Modify `Sources/ForgeClipApp/ForgeClipApp.swift`: use window-style menu bar extra for interactive history content.
- Create `Tests/ForgeClipCoreTests/HistoryMenuModelTests.swift`: model mapping/search/paste coverage with fake paste adapters.
- Modify `Tests/ForgeClipCoreTests/ClipboardPollingRunnerTests.swift`: add bootstrap coverage for combined app services.

---

### Task 1: Add History Menu Model

**Files:**
- Create: `Sources/ForgeClipAppSupport/HistoryMenuModel.swift`
- Create: `Tests/ForgeClipCoreTests/HistoryMenuModelTests.swift`

- [ ] **Step 1: Write failing model tests**

Create `Tests/ForgeClipCoreTests/HistoryMenuModelTests.swift`:

```swift
import Foundation
import Testing
@testable import ForgeClipAppSupport
@testable import ForgeClipCore

@MainActor
struct HistoryMenuModelTests {
    @Test func refreshLoadsRecentClipsAsMenuItems() throws {
        let fixture = HistoryMenuFixture()
        _ = try fixture.clipService.record(
            content: "older note",
            sourceAppName: "Notes",
            sourceBundleID: "com.apple.Notes",
            now: Date(timeIntervalSince1970: 100)
        )
        _ = try fixture.clipService.record(
            content: "swift build --product ForgeClipApp",
            sourceAppName: "Terminal",
            sourceBundleID: "com.apple.Terminal",
            now: Date(timeIntervalSince1970: 200)
        )

        fixture.model.refresh()

        #expect(fixture.model.items.map(\.preview) == [
            "swift build --product ForgeClipApp",
            "older note"
        ])
        #expect(fixture.model.items[0].contentTypeLabel == "shell")
        #expect(fixture.model.items[0].sourceLabel == "Terminal")
        #expect(fixture.model.items[0].copyCount == 1)
        #expect(fixture.model.lastErrorMessage == nil)
    }

    @Test func updateQueryLoadsSearchResults() throws {
        let fixture = HistoryMenuFixture()
        _ = try fixture.clipService.record(content: "release checklist", now: Date(timeIntervalSince1970: 100))
        _ = try fixture.clipService.record(content: "swift test --filter HistoryMenuModelTests", now: Date(timeIntervalSince1970: 200))

        fixture.model.updateQuery("swift")

        #expect(fixture.model.query == "swift")
        #expect(fixture.model.items.map(\.preview) == ["swift test --filter HistoryMenuModelTests"])
    }

    @Test func pasteDelegatesToPasteServiceAndRefreshesPasteCounts() throws {
        let fixture = HistoryMenuFixture()
        let item = try fixture.clipService.record(
            content: "menu paste sample",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        fixture.model.refresh()

        let result = fixture.model.paste(
            id: item.id,
            mode: .plainText,
            shouldTriggerPaste: false,
            now: Date(timeIntervalSince1970: 200)
        )

        guard case let .pasted(updated)? = result else {
            Issue.record("Expected pasted result, got \(String(describing: result))")
            return
        }
        #expect(updated.pasteCount == 1)
        #expect(fixture.writer.writes == [HistoryPasteWrite(content: "menu paste sample", mode: .plainText)])
        #expect(fixture.trigger.triggerCount == 0)
        #expect(fixture.model.items.first?.pasteCount == 1)
        #expect(fixture.model.lastErrorMessage == nil)
    }

    @Test func previewCollapsesWhitespaceAndTruncatesLongContent() throws {
        let fixture = HistoryMenuFixture(limit: 10)
        let longContent = "line one\n\nline two " + String(repeating: "a", count: 160)
        _ = try fixture.clipService.record(content: longContent, now: Date(timeIntervalSince1970: 100))

        fixture.model.refresh()

        #expect(fixture.model.items.first?.preview.hasPrefix("line one line two") == true)
        #expect(fixture.model.items.first?.preview.hasSuffix("...") == true)
        #expect(fixture.model.items.first?.preview.count == 140)
    }
}

private final class HistoryMenuFixture {
    let clipService: ClipService
    let writer: HistoryFakePasteboardWriter
    let trigger: HistoryFakePasteTrigger
    let model: HistoryMenuModel

    init(limit: Int = 10) {
        clipService = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        writer = HistoryFakePasteboardWriter()
        trigger = HistoryFakePasteTrigger()
        let pasteService = PasteService(
            clipService: clipService,
            pasteboardWriter: writer,
            pasteTrigger: trigger
        )
        model = HistoryMenuModel(
            clipService: clipService,
            pasteService: pasteService,
            limit: limit
        )
    }
}

private struct HistoryPasteWrite: Equatable {
    var content: String
    var mode: PasteMode
}

private final class HistoryFakePasteboardWriter: PasteboardWriting {
    private(set) var writes: [HistoryPasteWrite] = []

    func writeString(_ content: String, mode: PasteMode) throws {
        writes.append(HistoryPasteWrite(content: content, mode: mode))
    }
}

private final class HistoryFakePasteTrigger: PasteTriggering {
    private(set) var triggerCount = 0

    func triggerPaste() throws {
        triggerCount += 1
    }
}
```

- [ ] **Step 2: Run test to verify RED**

Run:

```bash
swift test --filter HistoryMenuModelTests
```

Expected: FAIL because `HistoryMenuModel` and `HistoryMenuItem` do not exist.

- [ ] **Step 3: Implement the model**

Create `Sources/ForgeClipAppSupport/HistoryMenuModel.swift` with:

```swift
import Combine
import Foundation
import ForgeClipCore

public struct HistoryMenuItem: Equatable, Identifiable {
    public var id: String
    public var preview: String
    public var contentTypeLabel: String
    public var sourceLabel: String
    public var lastCopiedAt: Date
    public var lastPastedAt: Date?
    public var copyCount: Int
    public var pasteCount: Int
    public var isPinned: Bool

    public init(clip: ClipItem, previewLimit: Int = 140) {
        id = clip.id
        preview = Self.preview(for: clip.content, limit: previewLimit)
        contentTypeLabel = clip.contentType.rawValue
        sourceLabel = clip.sourceAppName ?? clip.sourceBundleID ?? "Unknown App"
        lastCopiedAt = clip.lastCopiedAt
        lastPastedAt = clip.lastPastedAt
        copyCount = clip.copyCount
        pasteCount = clip.pasteCount
        isPinned = clip.isPinned
    }

    private static func preview(for content: String, limit: Int) -> String {
        let collapsed = content.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard collapsed.count > limit else {
            return collapsed
        }

        let suffixLength = 3
        let prefixCount = max(0, limit - suffixLength)
        let endIndex = collapsed.index(collapsed.startIndex, offsetBy: prefixCount)
        return String(collapsed[..<endIndex]) + "..."
    }
}

@MainActor
public final class HistoryMenuModel: ObservableObject {
    @Published public private(set) var query: String = ""
    @Published public private(set) var items: [HistoryMenuItem] = []
    @Published public private(set) var lastErrorMessage: String?

    private let clipService: ClipService
    private let pasteService: PasteService
    private let limit: Int

    public init(
        clipService: ClipService,
        pasteService: PasteService,
        limit: Int = 10
    ) {
        self.clipService = clipService
        self.pasteService = pasteService
        self.limit = limit
    }

    public func refresh() {
        load(query: query)
    }

    public func updateQuery(_ query: String) {
        self.query = query
        load(query: query)
    }

    @discardableResult
    public func paste(
        id: String,
        mode: PasteMode = .normal,
        shouldTriggerPaste: Bool = true,
        now: Date = Date()
    ) -> PasteResult? {
        do {
            let result = try pasteService.paste(
                id: id,
                mode: mode,
                shouldTriggerPaste: shouldTriggerPaste,
                now: now
            )
            refresh()
            return result
        } catch {
            lastErrorMessage = "Unable to paste clip: \(String(describing: type(of: error)))"
            return nil
        }
    }

    private func load(query: String) {
        do {
            let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
            let clips = try trimmedQuery.isEmpty
                ? clipService.recent(limit: limit)
                : clipService.search(query: trimmedQuery, limit: limit)
            items = clips.map(HistoryMenuItem.init)
            lastErrorMessage = nil
        } catch {
            items = []
            lastErrorMessage = "Unable to load history: \(String(describing: type(of: error)))"
        }
    }
}
```

- [ ] **Step 4: Run targeted model tests**

Run:

```bash
swift test --filter HistoryMenuModelTests
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipAppSupport/HistoryMenuModel.swift Tests/ForgeClipCoreTests/HistoryMenuModelTests.swift
git commit -m "feat: add history menu model"
```

---

### Task 2: Bootstrap Shared App Services

**Files:**
- Modify: `Sources/ForgeClipAppSupport/ForgeClipAppBootstrap.swift`
- Modify: `Tests/ForgeClipCoreTests/ClipboardPollingRunnerTests.swift`

- [ ] **Step 1: Write failing bootstrap test**

Append this test inside `ClipboardPollingRunnerTests`:

```swift
    @MainActor
    @Test func bootstrapCreatesAppServicesWithHistoryMenuModel() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ForgeClipAppBootstrap-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let path = directory.appendingPathComponent("forgeclip.sqlite").path
        let scheduler = ManualPollingScheduler()

        let services = try ForgeClipAppBootstrap.makeAppServices(
            databasePath: path,
            scheduler: scheduler
        )

        services.pollingRunner.start()
        services.historyMenuModel.refresh()

        #expect(scheduler.intervals == [1.0])
        #expect(services.pollingRunner.status.isRunning)
        #expect(services.historyMenuModel.items.isEmpty)
    }
```

- [ ] **Step 2: Run test to verify RED**

Run:

```bash
swift test --filter ClipboardPollingRunnerTests/bootstrapCreatesAppServicesWithHistoryMenuModel
```

Expected: FAIL because `makeAppServices` does not exist.

- [ ] **Step 3: Add combined app services factory**

Modify `Sources/ForgeClipAppSupport/ForgeClipAppBootstrap.swift`:

```swift
public struct ForgeClipAppServices {
    public var pollingRunner: ClipboardPollingRunner
    public var historyMenuModel: HistoryMenuModel

    public init(
        pollingRunner: ClipboardPollingRunner,
        historyMenuModel: HistoryMenuModel
    ) {
        self.pollingRunner = pollingRunner
        self.historyMenuModel = historyMenuModel
    }
}
```

Then add this method inside `ForgeClipAppBootstrap`:

```swift
    @MainActor
    public static func makeAppServices(
        databasePath: String,
        scheduler: ClipboardPollingScheduling = FoundationPollingScheduler(),
        pasteboardWriter: PasteboardWriting = SystemPasteboardWriter(),
        pasteTrigger: PasteTriggering = SystemPasteTrigger()
    ) throws -> ForgeClipAppServices {
        let store = try SQLiteClipStore(path: databasePath)
        let service = ClipService(store: store, processor: ClipProcessor())
        let monitor = ClipboardMonitor(
            pasteboard: SystemPasteboardReader(),
            sourceApplicationProvider: WorkspaceSourceApplicationProvider(),
            exclusionChecker: StaticAppExclusionChecker(),
            service: service
        )
        let runner = ClipboardPollingRunner(monitor: monitor, scheduler: scheduler)
        let pasteService = PasteService(
            clipService: service,
            pasteboardWriter: pasteboardWriter,
            pasteTrigger: pasteTrigger
        )
        let historyMenuModel = HistoryMenuModel(
            clipService: service,
            pasteService: pasteService
        )

        return ForgeClipAppServices(
            pollingRunner: runner,
            historyMenuModel: historyMenuModel
        )
    }
```

- [ ] **Step 4: Run targeted bootstrap test**

Run:

```bash
swift test --filter ClipboardPollingRunnerTests/bootstrapCreatesAppServicesWithHistoryMenuModel
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipAppSupport/ForgeClipAppBootstrap.swift Tests/ForgeClipCoreTests/ClipboardPollingRunnerTests.swift
git commit -m "feat: bootstrap shared app services"
```

---

### Task 3: Wire Menu Bar UI

**Files:**
- Modify: `Sources/ForgeClipApp/ForgeClipAppModel.swift`
- Modify: `Sources/ForgeClipApp/MenuBarContentView.swift`
- Modify: `Sources/ForgeClipApp/ForgeClipApp.swift`

- [ ] **Step 1: Update app model to own history services**

Modify `Sources/ForgeClipApp/ForgeClipAppModel.swift`:

```swift
@Published private(set) var historyMenuModel: HistoryMenuModel?
```

Replace service creation in `startAtLaunch()` with:

```swift
let services = try ForgeClipAppBootstrap.makeAppServices(databasePath: resolvedPath)
databasePath = resolvedPath
runner = services.pollingRunner
historyMenuModel = services.historyMenuModel
services.historyMenuModel.refresh()
services.pollingRunner.start(interval: pollInterval)
```

- [ ] **Step 2: Render history search and rows**

Replace `Sources/ForgeClipApp/MenuBarContentView.swift` with a compact SwiftUI window containing:

```swift
HistoryMenuView(
    history: history,
    quitAction: model.quit
)
MonitoringFooterView(
    runner: runner,
    databasePath: model.databasePath,
    startAction: model.startMonitoring,
    stopAction: model.stopMonitoring
)
```

Each `HistoryClipRow` uses icon-only paste buttons with `.help("Paste")` and `.help("Paste Plain")`, calling `history.paste(id:mode:)`.

- [ ] **Step 3: Use window style for interactive menu content**

Modify `Sources/ForgeClipApp/ForgeClipApp.swift`:

```swift
.menuBarExtraStyle(.window)
```

- [ ] **Step 4: Build app target**

Run:

```bash
swift build --product ForgeClipApp
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipApp/ForgeClipAppModel.swift Sources/ForgeClipApp/MenuBarContentView.swift Sources/ForgeClipApp/ForgeClipApp.swift
git commit -m "feat: show clipboard history in menu bar"
```

---

### Task 4: Final Validation And Merge

**Files:**
- No new source files unless validation exposes a bug.

- [ ] **Step 1: Run focused history checks**

Run:

```bash
swift test --filter HistoryMenuModelTests
swift test --filter ClipboardPollingRunnerTests/bootstrapCreatesAppServicesWithHistoryMenuModel
```

Expected: PASS.

- [ ] **Step 2: Run package validation**

Run:

```bash
swift test
swift build --product ForgeClipApp
```

Expected: PASS.

- [ ] **Step 3: Merge back to main**

Run from the main checkout:

```bash
git merge history-menu
```

Expected: fast-forward or clean merge.

- [ ] **Step 4: Commit merge if needed and report**

Report changed files, commands run, and remaining limitations: no independent panel, no hotkey row navigation, no UI screenshot automation in this slice.
