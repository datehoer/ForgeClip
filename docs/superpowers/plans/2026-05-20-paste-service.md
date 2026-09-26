# PasteService Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the paste core that writes selected clip text back to the pasteboard, optionally triggers Cmd+V, and updates paste metadata.

**Architecture:** Keep paste orchestration in `ForgeClipCore` behind `PasteboardWriting` and `PasteTriggering` protocol boundaries. `PasteService` uses `ClipService` for lookup and metadata updates; AppKit/CoreGraphics system adapters live separately so tests never touch the live pasteboard or keyboard.

**Tech Stack:** Swift 6.1, Swift Package Manager, Swift Testing, Foundation, AppKit `NSPasteboard`, CoreGraphics `CGEvent`, GRDB-backed storage through existing `SQLiteClipStore`.

---

## File Structure

- Modify `Sources/ForgeClipCore/ClipService.swift`: add `recordPaste(id:now:)`.
- Create `Sources/ForgeClipCore/PasteService.swift`: paste mode, result, protocols, errors, and service.
- Create `Sources/ForgeClipCore/SystemPasteAdapters.swift`: AppKit/CoreGraphics production adapters.
- Modify `Tests/ForgeClipCoreTests/ClipServiceTests.swift`: paste metadata update coverage.
- Create `Tests/ForgeClipCoreTests/PasteServiceTests.swift`: fake writer/trigger and SQLite persistence coverage.

---

### Task 1: Add ClipService Paste Metadata Update

**Files:**
- Modify: `Sources/ForgeClipCore/ClipService.swift`
- Modify: `Tests/ForgeClipCoreTests/ClipServiceTests.swift`

- [ ] **Step 1: Write the failing paste metadata test**

Append to `Tests/ForgeClipCoreTests/ClipServiceTests.swift`:

```swift
@Test func recordPasteUpdatesPasteMetadata() throws {
    let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
    let item = try service.record(
        content: "paste target",
        now: Date(timeIntervalSince1970: 100)
    ).acceptedItem!

    let updated = try service.recordPaste(
        id: item.id,
        now: Date(timeIntervalSince1970: 200)
    )

    #expect(updated?.id == item.id)
    #expect(updated?.pasteCount == 1)
    #expect(updated?.lastPastedAt == Date(timeIntervalSince1970: 200))
    #expect(updated?.updatedAt == Date(timeIntervalSince1970: 200))
}
```

- [ ] **Step 2: Run test to verify RED**

Run:

```bash
swift test --filter ClipServiceTests/recordPasteUpdatesPasteMetadata
```

Expected: FAIL because `ClipService.recordPaste(id:now:)` does not exist.

- [ ] **Step 3: Implement metadata update**

Add this method to `ClipService` before `private func sorted(_:)`:

```swift
@discardableResult
public func recordPaste(id: String, now: Date = Date()) throws -> ClipItem? {
    guard var item = try store.item(id: id) else {
        return nil
    }

    item.pasteCount += 1
    item.lastPastedAt = now
    item.updatedAt = now
    try store.save(item)
    return item
}
```

- [ ] **Step 4: Run targeted test**

Run:

```bash
swift test --filter ClipServiceTests/recordPasteUpdatesPasteMetadata
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipCore/ClipService.swift Tests/ForgeClipCoreTests/ClipServiceTests.swift
git commit -m "feat: track clip paste metadata"
```

---

### Task 2: Add PasteService Core Behavior

**Files:**
- Create: `Sources/ForgeClipCore/PasteService.swift`
- Create: `Tests/ForgeClipCoreTests/PasteServiceTests.swift`

- [ ] **Step 1: Write failing PasteService tests**

Create `Tests/ForgeClipCoreTests/PasteServiceTests.swift`:

```swift
import Foundation
import Testing
@testable import ForgeClipCore

struct PasteServiceTests {
    @Test func missingClipDoesNotWriteOrTrigger() throws {
        let fixture = PasteFixture()

        let result = try fixture.pasteService.paste(
            id: "missing",
            shouldTriggerPaste: true,
            now: Date(timeIntervalSince1970: 200)
        )

        #expect(result == .missingClip(id: "missing"))
        #expect(fixture.writer.writes.isEmpty)
        #expect(fixture.trigger.triggerCount == 0)
    }

    @Test func writeOnlyPasteWritesContentAndUpdatesMetadata() throws {
        let fixture = PasteFixture()
        let item = try fixture.clipService.record(
            content: "plain paste text",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!

        let result = try fixture.pasteService.paste(
            id: item.id,
            shouldTriggerPaste: false,
            now: Date(timeIntervalSince1970: 200)
        )

        guard case let .pasted(updated) = result else {
            Issue.record("Expected pasted result, got \(result)")
            return
        }
        #expect(fixture.writer.writes == [PasteWrite(content: "plain paste text", mode: .normal)])
        #expect(fixture.trigger.triggerCount == 0)
        #expect(updated.pasteCount == 1)
        #expect(updated.lastPastedAt == Date(timeIntervalSince1970: 200))
    }

    @Test func triggeredPasteWritesContentUpdatesMetadataAndTriggersOnce() throws {
        let fixture = PasteFixture()
        let item = try fixture.clipService.record(
            content: "swift test",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!

        let result = try fixture.pasteService.paste(
            id: item.id,
            shouldTriggerPaste: true,
            now: Date(timeIntervalSince1970: 200)
        )

        guard case let .pasted(updated) = result else {
            Issue.record("Expected pasted result, got \(result)")
            return
        }
        #expect(fixture.writer.writes == [PasteWrite(content: "swift test", mode: .normal)])
        #expect(fixture.trigger.triggerCount == 1)
        #expect(updated.pasteCount == 1)
    }

    @Test func plainTextModeIsPreservedForPasteboardWriter() throws {
        let fixture = PasteFixture()
        let item = try fixture.clipService.record(
            content: "{\"message\":\"ok\"}",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!

        _ = try fixture.pasteService.paste(
            id: item.id,
            mode: .plainText,
            shouldTriggerPaste: false,
            now: Date(timeIntervalSince1970: 200)
        )

        #expect(fixture.writer.writes == [PasteWrite(content: "{\"message\":\"ok\"}", mode: .plainText)])
    }
}

private final class PasteFixture {
    let clipService: ClipService
    let writer: FakePasteboardWriter
    let trigger: FakePasteTrigger
    let pasteService: PasteService

    init() {
        clipService = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        writer = FakePasteboardWriter()
        trigger = FakePasteTrigger()
        pasteService = PasteService(
            clipService: clipService,
            pasteboardWriter: writer,
            pasteTrigger: trigger
        )
    }
}

private struct PasteWrite: Equatable {
    var content: String
    var mode: PasteMode
}

private final class FakePasteboardWriter: PasteboardWriting {
    private(set) var writes: [PasteWrite] = []

    func writeString(_ content: String, mode: PasteMode) throws {
        writes.append(PasteWrite(content: content, mode: mode))
    }
}

private final class FakePasteTrigger: PasteTriggering {
    private(set) var triggerCount = 0

    func triggerPaste() throws {
        triggerCount += 1
    }
}
```

- [ ] **Step 2: Run tests to verify RED**

Run:

```bash
swift test --filter PasteServiceTests
```

Expected: FAIL because `PasteService`, `PasteMode`, `PasteboardWriting`, and `PasteTriggering` do not exist.

- [ ] **Step 3: Implement PasteService**

Create `Sources/ForgeClipCore/PasteService.swift`:

```swift
import Foundation

public enum PasteMode: Equatable {
    case normal
    case plainText
}

public enum PasteResult: Equatable {
    case missingClip(id: String)
    case pasted(ClipItem)
}

public enum PasteServiceError: Error, Equatable {
    case pasteboardWriteFailed
    case pasteTriggerUnavailable
}

public protocol PasteboardWriting: AnyObject {
    func writeString(_ content: String, mode: PasteMode) throws
}

public protocol PasteTriggering: AnyObject {
    func triggerPaste() throws
}

public final class PasteService {
    private let clipService: ClipService
    private let pasteboardWriter: PasteboardWriting
    private let pasteTrigger: PasteTriggering

    public init(
        clipService: ClipService,
        pasteboardWriter: PasteboardWriting,
        pasteTrigger: PasteTriggering
    ) {
        self.clipService = clipService
        self.pasteboardWriter = pasteboardWriter
        self.pasteTrigger = pasteTrigger
    }

    @discardableResult
    public func paste(
        id: String,
        mode: PasteMode = .normal,
        shouldTriggerPaste: Bool = true,
        now: Date = Date()
    ) throws -> PasteResult {
        guard let item = try clipService.get(id: id) else {
            return .missingClip(id: id)
        }

        try pasteboardWriter.writeString(item.content, mode: mode)
        guard let updated = try clipService.recordPaste(id: id, now: now) else {
            return .missingClip(id: id)
        }

        if shouldTriggerPaste {
            try pasteTrigger.triggerPaste()
        }

        return .pasted(updated)
    }
}
```

- [ ] **Step 4: Run targeted tests**

Run:

```bash
swift test --filter PasteServiceTests
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipCore/PasteService.swift Tests/ForgeClipCoreTests/PasteServiceTests.swift
git commit -m "feat: add paste service core"
```

---

### Task 3: Add System Paste Adapters And SQLite Coverage

**Files:**
- Create: `Sources/ForgeClipCore/SystemPasteAdapters.swift`
- Modify: `Tests/ForgeClipCoreTests/PasteServiceTests.swift`

- [ ] **Step 1: Add failing SQLite persistence test**

Append to `PasteServiceTests`:

```swift
@Test func sqliteBackedPastePersistsMetadataAcrossReopen() throws {
    let path = try temporaryDatabasePath()
    let clipService = try ClipService(
        store: SQLiteClipStore(path: path),
        processor: ClipProcessor()
    )
    let item = try clipService.record(
        content: "persisted paste text",
        now: Date(timeIntervalSince1970: 100)
    ).acceptedItem!
    let writer = FakePasteboardWriter()
    let trigger = FakePasteTrigger()
    let pasteService = PasteService(
        clipService: clipService,
        pasteboardWriter: writer,
        pasteTrigger: trigger
    )

    _ = try pasteService.paste(
        id: item.id,
        shouldTriggerPaste: false,
        now: Date(timeIntervalSince1970: 200)
    )

    let reopened = try ClipService(
        store: SQLiteClipStore(path: path),
        processor: ClipProcessor()
    )
    let persisted = try reopened.get(id: item.id)

    #expect(persisted?.pasteCount == 1)
    #expect(persisted?.lastPastedAt == Date(timeIntervalSince1970: 200))
}

private func temporaryDatabasePath() throws -> String {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("ForgeClipPasteServiceTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory.appendingPathComponent("forgeclip.sqlite").path
}
```

- [ ] **Step 2: Run test**

Run:

```bash
swift test --filter PasteServiceTests/sqliteBackedPastePersistsMetadataAcrossReopen
```

Expected: PASS if Task 2 and SQLite storage already support paste fields. If it fails, fix the persistence mapping before continuing.

- [ ] **Step 3: Add system adapters**

Create `Sources/ForgeClipCore/SystemPasteAdapters.swift`:

```swift
#if canImport(AppKit)
import AppKit
import CoreGraphics
import Foundation

public final class SystemPasteboardWriter: PasteboardWriting {
    private let pasteboard: NSPasteboard

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    public func writeString(_ content: String, mode: PasteMode) throws {
        pasteboard.clearContents()
        guard pasteboard.setString(content, forType: .string) else {
            throw PasteServiceError.pasteboardWriteFailed
        }
    }
}

public final class SystemPasteTrigger: PasteTriggering {
    private let virtualKeyV: CGKeyCode = 0x09

    public init() {}

    public func triggerPaste() throws {
        guard let keyDown = CGEvent(
            keyboardEventSource: nil,
            virtualKey: virtualKeyV,
            keyDown: true
        ),
        let keyUp = CGEvent(
            keyboardEventSource: nil,
            virtualKey: virtualKeyV,
            keyDown: false
        ) else {
            throw PasteServiceError.pasteTriggerUnavailable
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}
#endif
```

- [ ] **Step 4: Run targeted tests and build**

Run:

```bash
swift test --filter PasteServiceTests
swift build
```

Expected: PASS and system adapters compile.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipCore/SystemPasteAdapters.swift Tests/ForgeClipCoreTests/PasteServiceTests.swift
git commit -m "feat: add system paste adapters"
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
git merge --no-ff feature/paste-service
```

Expected: Merge succeeds without conflicts.

---

## Self-Review

- Spec coverage: pasteboard write, optional Cmd+V trigger, metadata update, SQLite persistence, and system adapter compilation are covered.
- Deferred scope: history panel UI, global hotkey registration, Accessibility permission onboarding, rich text/images, app-specific retry handling, and packaging remain out of this slice.
- Placeholder scan: no unfinished placeholder markers.
- Type consistency: `PasteService`, `PasteMode`, `PasteResult`, `PasteboardWriting`, `PasteTriggering`, and `recordPaste(id:now:)` are defined before use.

