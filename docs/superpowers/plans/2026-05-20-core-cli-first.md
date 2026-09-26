# Core CLI First Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the first testable Swift Package slice for ForgeClip core processing and CLI output.

**Architecture:** Create `ForgeClipCore` as a reusable library and `forgeclip` as a thin executable wrapper. Keep persistence behind a `ClipStore` protocol; this slice uses `InMemoryClipStore` for tests and does not claim v0.1 durable SQLite storage yet.

**Tech Stack:** Swift 6.1, Swift Package Manager, Swift Testing, Foundation, CryptoKit.

---

## File Structure

- Create `Package.swift`: package manifest with library, executable, and test targets.
- Create `Sources/ForgeClipCore/ClipItem.swift`: clip model, content type enum, JSON coding keys.
- Create `Sources/ForgeClipCore/ClipProcessor.swift`: SHA-256 hash, sensitive skip checks, length checks, type detection.
- Create `Sources/ForgeClipCore/ClipStore.swift`: store protocol and in-memory store.
- Create `Sources/ForgeClipCore/ClipService.swift`: record/recent/get/search/pin orchestration.
- Create `Sources/ForgeClipCore/ForgeClipCLI.swift`: CLI parser and output formatter with injected service.
- Create `Sources/forgeclip/main.swift`: executable entrypoint.
- Create `Tests/ForgeClipCoreTests/ClipProcessorTests.swift`: processor tests.
- Create `Tests/ForgeClipCoreTests/ClipServiceTests.swift`: service tests.
- Create `Tests/ForgeClipCoreTests/ForgeClipCLITests.swift`: CLI formatting tests.

---

### Task 1: Swift Package Skeleton

**Files:**
- Create: `Package.swift`
- Create: `Sources/ForgeClipCore/ClipItem.swift`
- Create: `Sources/forgeclip/main.swift`
- Create: `Tests/ForgeClipCoreTests/ClipProcessorTests.swift`

- [ ] **Step 1: Write the failing package test**

```swift
import Testing
@testable import ForgeClipCore

struct ClipProcessorTests {
    @Test func packageLoadsCoreTarget() {
        #expect(ClipContentType.text.rawValue == "text")
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter ClipProcessorTests/testPackageLoadsCoreTarget`

Expected: FAIL because `Package.swift` or `ClipContentType` does not exist yet.

- [ ] **Step 3: Create minimal package and model**

```swift
// Package.swift
// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "ForgeClip",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ForgeClipCore", targets: ["ForgeClipCore"]),
        .executable(name: "forgeclip", targets: ["forgeclip"])
    ],
    targets: [
        .target(name: "ForgeClipCore"),
        .executableTarget(name: "forgeclip", dependencies: ["ForgeClipCore"]),
        .testTarget(name: "ForgeClipCoreTests", dependencies: ["ForgeClipCore"])
    ]
)
```

```swift
// Sources/ForgeClipCore/ClipItem.swift
import Foundation

public enum ClipContentType: String, Codable, CaseIterable, Equatable {
    case text
    case code
    case json
    case url
    case shell
    case log
    case prompt
}
```

```swift
// Sources/forgeclip/main.swift
import ForgeClipCore

print("ForgeClip CLI")
```

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter ClipProcessorTests/testPackageLoadsCoreTarget`

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Package.swift Sources Tests
git commit -m "chore: scaffold Swift package"
```

---

### Task 2: Clip Model And Processor

**Files:**
- Modify: `Sources/ForgeClipCore/ClipItem.swift`
- Create: `Sources/ForgeClipCore/ClipProcessor.swift`
- Modify: `Tests/ForgeClipCoreTests/ClipProcessorTests.swift`

- [ ] **Step 1: Write failing processor tests**

Add tests for JSON detection, URL detection, shell detection, sensitive skipping, and stable hashing:

```swift
@Test func processorBuildsJSONClipWithStableHash() throws {
    let processor = ClipProcessor()
    let result = processor.process(
        content: "{\"error\":\"timeout\"}",
        sourceAppName: "Terminal",
        sourceBundleID: "com.apple.Terminal",
        now: Date(timeIntervalSince1970: 100)
    )

    guard case let .accepted(item) = result else {
        Issue.record("Expected accepted clip")
        return
    }

    #expect(item.contentType == .json)
    #expect(item.sourceAppName == "Terminal")
    #expect(item.sourceBundleID == "com.apple.Terminal")
    #expect(item.copyCount == 1)
    #expect(!item.contentHash.isEmpty)
    #expect(item.contentHash == processor.hash(for: "{\"error\":\"timeout\"}"))
}

@Test func processorSkipsSensitiveContentByDefault() {
    let processor = ClipProcessor()
    let result = processor.process(content: "authorization: Bearer redacted-token")

    #expect(result == .skipped(.sensitiveContent))
}

@Test func processorDetectsURLShellLogCodeAndText() {
    let processor = ClipProcessor()

    #expect(processor.detectType(for: "https://example.com/a") == .url)
    #expect(processor.detectType(for: "git status --short") == .shell)
    #expect(processor.detectType(for: "Traceback: failed with exception") == .log)
    #expect(processor.detectType(for: "func parseJob() -> String { \"ok\" }") == .code)
    #expect(processor.detectType(for: "plain note") == .text)
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter ClipProcessorTests`

Expected: FAIL because `ClipProcessor`, `ClipItem`, and skip result types are missing.

- [ ] **Step 3: Implement minimal processor**

Define `ClipItem`, `ClipProcessingResult`, `ClipSkipReason`, and `ClipProcessor` with SHA-256 hashing, max length, sensitive keyword checks, and PRD type detection priority.

- [ ] **Step 4: Run processor tests**

Run: `swift test --filter ClipProcessorTests`

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipCore Tests/ForgeClipCoreTests/ClipProcessorTests.swift
git commit -m "feat: add clip processor"
```

---

### Task 3: Store And Service

**Files:**
- Create: `Sources/ForgeClipCore/ClipStore.swift`
- Create: `Sources/ForgeClipCore/ClipService.swift`
- Create: `Tests/ForgeClipCoreTests/ClipServiceTests.swift`

- [ ] **Step 1: Write failing service tests**

```swift
import Testing
@testable import ForgeClipCore

struct ClipServiceTests {
    @Test func recordingDuplicateContentUpdatesExistingClip() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())

        _ = try service.record(content: "same content", now: Date(timeIntervalSince1970: 100))
        _ = try service.record(content: "same content", now: Date(timeIntervalSince1970: 200))

        let clips = try service.recent(limit: 10)
        #expect(clips.count == 1)
        #expect(clips[0].copyCount == 2)
        #expect(clips[0].lastCopiedAt == Date(timeIntervalSince1970: 200))
    }

    @Test func searchMatchesContentTypeAndSourceAppCaseInsensitively() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())

        _ = try service.record(content: "{\"error\":\"timeout\"}", sourceAppName: "Terminal")
        _ = try service.record(content: "plain note", sourceAppName: "Notes")

        #expect(try service.search(query: "ERROR", limit: 10).count == 1)
        #expect(try service.search(query: "json", limit: 10).count == 1)
        #expect(try service.search(query: "terminal", limit: 10).count == 1)
    }

    @Test func pinnedClipsSortBeforeUnpinnedClips() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())

        let older = try service.record(content: "older", now: Date(timeIntervalSince1970: 100)).acceptedItem!
        _ = try service.record(content: "newer", now: Date(timeIntervalSince1970: 200))
        _ = try service.setPinned(id: older.id, isPinned: true)

        let clips = try service.recent(limit: 10)
        #expect(clips.first?.id == older.id)
        #expect(clips.first?.isPinned == true)
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter ClipServiceTests`

Expected: FAIL because service and store types are missing.

- [ ] **Step 3: Implement store and service**

Implement synchronous `ClipStore`, `InMemoryClipStore`, and `ClipService` with record, recent, get, search, and pin/unpin behavior. Add a small `acceptedItem` helper on `ClipProcessingResult` for tests and callers.

- [ ] **Step 4: Run service tests**

Run: `swift test --filter ClipServiceTests`

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipCore Tests/ForgeClipCoreTests/ClipServiceTests.swift
git commit -m "feat: add clip service"
```

---

### Task 4: CLI Parser And JSON Output

**Files:**
- Create: `Sources/ForgeClipCore/ForgeClipCLI.swift`
- Modify: `Sources/forgeclip/main.swift`
- Create: `Tests/ForgeClipCoreTests/ForgeClipCLITests.swift`

- [ ] **Step 1: Write failing CLI tests**

```swift
import Testing
@testable import ForgeClipCore

struct ForgeClipCLITests {
    @Test func recentJSONOutputsPRDFields() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        _ = try service.record(
            content: "{\"error\":\"timeout\"}",
            sourceAppName: "Terminal",
            now: Date(timeIntervalSince1970: 100)
        )
        let cli = ForgeClipCLI(service: service)

        let result = cli.run(arguments: ["recent", "--limit", "5", "--json"])

        #expect(result.exitCode == 0)
        #expect(result.stdout.contains("\"content_type\":\"json\""))
        #expect(result.stdout.contains("\"source_app\":\"Terminal\""))
        #expect(result.stdout.contains("\"is_pinned\":false"))
    }

    @Test func searchJSONReturnsOnlyMatches() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        _ = try service.record(content: "error one")
        _ = try service.record(content: "plain note")
        let cli = ForgeClipCLI(service: service)

        let result = cli.run(arguments: ["search", "error", "--limit", "10", "--json"])

        #expect(result.exitCode == 0)
        #expect(result.stdout.contains("error one"))
        #expect(!result.stdout.contains("plain note"))
    }

    @Test func missingClipReturnsNonZeroWithoutSecretOutput() {
        let cli = ForgeClipCLI(service: ClipService(store: InMemoryClipStore(), processor: ClipProcessor()))

        let result = cli.run(arguments: ["get", "clip_missing"])

        #expect(result.exitCode == 1)
        #expect(result.stderr.contains("not found"))
        #expect(!result.stderr.lowercased().contains("token"))
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter ForgeClipCLITests`

Expected: FAIL because `ForgeClipCLI` does not exist.

- [ ] **Step 3: Implement CLI**

Implement `ForgeClipCLI.run(arguments:)` with `recent`, `get`, `search`, `pin`, `unpin`, `--limit`, and `--json`. Keep `main.swift` thin: create an empty in-memory service, run the CLI, print stdout/stderr, and exit with the returned code.

- [ ] **Step 4: Run CLI tests**

Run: `swift test --filter ForgeClipCLITests`

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipCore/ForgeClipCLI.swift Sources/forgeclip/main.swift Tests/ForgeClipCoreTests/ForgeClipCLITests.swift
git commit -m "feat: add forgeclip cli"
```

---

### Task 5: Full Validation

**Files:**
- Modify only if validation reveals a defect.

- [ ] **Step 1: Run full test suite**

Run: `swift test`

Expected: PASS with all ForgeClipCore tests green.

- [ ] **Step 2: Run build**

Run: `swift build`

Expected: PASS and produce `.build/debug/forgeclip`.

- [ ] **Step 3: Run CLI smoke commands**

Run:

```bash
.build/debug/forgeclip recent --limit 5 --json
.build/debug/forgeclip search error --limit 5 --json
```

Expected: exit code 0 and `[]` output because durable persistence is not implemented in this slice.

- [ ] **Step 4: Commit any validation fixes**

```bash
git add .
git commit -m "test: validate core cli slice"
```

Only create this commit if files changed during validation.

---

## Coverage Check

- PRD v0.1 core data model: covered by `ClipItem`.
- Deduplication: covered by `ClipServiceTests`.
- Type detection: covered by `ClipProcessorTests`.
- Sensitive skip: covered by `ClipProcessorTests`.
- CLI JSON shape: covered by `ForgeClipCLITests`.
- Durable SQLite/GRDB storage: explicitly deferred to next slice.
- macOS UI, global hotkey, paste simulation: explicitly deferred to app slice.
