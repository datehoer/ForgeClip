# SQLite Persistence Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a GRDB-backed SQLite store so ForgeClip Core and CLI can use durable clip history.

**Architecture:** Keep `ClipStore` as the storage boundary and add `SQLiteClipStore` as a second implementation beside `InMemoryClipStore`. `ForgeClipDatabase` owns migrations and default database path; `main.swift` opens SQLite and injects it into the existing service-driven CLI.

**Tech Stack:** Swift 6.1, Swift Package Manager, Swift Testing, Foundation, GRDB.swift v7.5.

---

## File Structure

- Modify `Package.swift`: add GRDB dependency and product to `ForgeClipCore`.
- Create `Sources/ForgeClipCore/ForgeClipDatabase.swift`: migration and default path helper.
- Create `Sources/ForgeClipCore/SQLiteClipStore.swift`: GRDB-backed `ClipStore`.
- Modify `Sources/forgeclip/main.swift`: open SQLite instead of in-memory storage.
- Create `Tests/ForgeClipCoreTests/SQLiteClipStoreTests.swift`: persistence and service integration tests.
- Modify `Tests/ForgeClipCoreTests/ForgeClipCLITests.swift`: verify CLI contract with SQLite-backed service.

---

### Task 1: Add GRDB Dependency And Database Migration

**Files:**
- Modify: `Package.swift`
- Create: `Sources/ForgeClipCore/ForgeClipDatabase.swift`
- Create: `Tests/ForgeClipCoreTests/SQLiteClipStoreTests.swift`

- [ ] **Step 1: Write the failing migration test**

Create `Tests/ForgeClipCoreTests/SQLiteClipStoreTests.swift`:

```swift
import Foundation
import GRDB
import Testing
@testable import ForgeClipCore

struct SQLiteClipStoreTests {
    @Test func migrationCreatesClipsTable() throws {
        let dbQueue = try DatabaseQueue()

        try ForgeClipDatabase.migrate(dbQueue)

        let tableExists = try dbQueue.read { db in
            try Bool.fetchOne(
                db,
                sql: "SELECT EXISTS(SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'clips')"
            ) ?? false
        }
        #expect(tableExists)
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter SQLiteClipStoreTests/migrationCreatesClipsTable`

Expected: FAIL because GRDB and `ForgeClipDatabase` are not available.

- [ ] **Step 3: Add dependency and minimal migration**

Update `Package.swift`:

```swift
.package(url: "https://github.com/groue/GRDB.swift.git", from: "7.5.0")
```

Add `.product(name: "GRDB", package: "GRDB.swift")` to the `ForgeClipCore` target dependencies.

Create `ForgeClipDatabase.migrate(_:)` with a `DatabaseMigrator` migration named `createClips` that creates `clips` and indexes.

- [ ] **Step 4: Run migration test**

Run: `swift test --filter SQLiteClipStoreTests/migrationCreatesClipsTable`

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Package.swift Package.resolved Sources/ForgeClipCore/ForgeClipDatabase.swift Tests/ForgeClipCoreTests/SQLiteClipStoreTests.swift
git commit -m "feat: add sqlite database migration"
```

---

### Task 2: Implement SQLiteClipStore

**Files:**
- Create: `Sources/ForgeClipCore/SQLiteClipStore.swift`
- Modify: `Tests/ForgeClipCoreTests/SQLiteClipStoreTests.swift`

- [ ] **Step 1: Write failing persistence tests**

Add tests that save a clip, reopen the same path, fetch by id/hash, and preserve pin state:

```swift
@Test func sqliteStorePersistsClipAcrossReopen() throws {
    let path = try temporaryDatabasePath()
    let now = Date(timeIntervalSince1970: 100)
    let item = ClipItem(
        id: "clip_test",
        content: "{\"error\":\"timeout\"}",
        contentHash: "hash_test",
        contentType: .json,
        sourceAppName: "Terminal",
        sourceBundleID: "com.apple.Terminal",
        createdAt: now,
        updatedAt: now,
        lastCopiedAt: now,
        copyCount: 2,
        isPinned: true,
        tags: ["debug"]
    )

    try SQLiteClipStore(path: path).save(item)
    let reopened = try SQLiteClipStore(path: path)

    let byID = try reopened.item(id: "clip_test")
    let byHash = try reopened.item(contentHash: "hash_test")

    #expect(byID == item)
    #expect(byHash?.id == "clip_test")
}

@Test func clipServiceDeduplicatesWithSQLiteStore() throws {
    let path = try temporaryDatabasePath()
    let service = try ClipService(
        store: SQLiteClipStore(path: path),
        processor: ClipProcessor()
    )

    _ = try service.record(content: "same content", now: Date(timeIntervalSince1970: 100))
    _ = try service.record(content: "same content", now: Date(timeIntervalSince1970: 200))

    let reopened = try ClipService(
        store: SQLiteClipStore(path: path),
        processor: ClipProcessor()
    )
    let clips = try reopened.recent(limit: 10)

    #expect(clips.count == 1)
    #expect(clips[0].copyCount == 2)
    #expect(clips[0].lastCopiedAt == Date(timeIntervalSince1970: 200))
}
```

Also add a private `temporaryDatabasePath()` helper in the test file.

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter SQLiteClipStoreTests`

Expected: FAIL because `SQLiteClipStore` does not exist.

- [ ] **Step 3: Implement SQLiteClipStore**

Implement `SQLiteClipStore` using `DatabaseQueue`, raw SQL with bound arguments, Unix timestamp date storage, JSON-encoded tags, and `ClipStore` methods: `allItems`, `item(id:)`, `item(contentHash:)`, and `save`.

- [ ] **Step 4: Run SQLite store tests**

Run: `swift test --filter SQLiteClipStoreTests`

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipCore/SQLiteClipStore.swift Tests/ForgeClipCoreTests/SQLiteClipStoreTests.swift
git commit -m "feat: add sqlite clip store"
```

---

### Task 3: Wire CLI Runtime To SQLite

**Files:**
- Modify: `Sources/forgeclip/main.swift`
- Modify: `Tests/ForgeClipCoreTests/ForgeClipCLITests.swift`

- [ ] **Step 1: Add a SQLite-backed CLI contract test**

Append to `ForgeClipCLITests`:

```swift
@Test func recentJSONWorksWithSQLiteBackedService() throws {
    let path = try temporaryDatabasePath()
    let service = try ClipService(
        store: SQLiteClipStore(path: path),
        processor: ClipProcessor()
    )
    _ = try service.record(
        content: "{\"error\":\"timeout\"}",
        sourceAppName: "Terminal",
        now: Date(timeIntervalSince1970: 100)
    )

    let reopened = try ClipService(
        store: SQLiteClipStore(path: path),
        processor: ClipProcessor()
    )
    let cli = ForgeClipCLI(service: reopened)

    let result = cli.run(arguments: ["recent", "--limit", "5", "--json"])

    #expect(result.exitCode == 0)
    #expect(result.stdout.contains("\"content_type\":\"json\""))
    #expect(result.stdout.contains("\"source_app\":\"Terminal\""))
}
```

Add the same private `temporaryDatabasePath()` helper if the test file does not have it.

- [ ] **Step 2: Run CLI tests to verify the new test fails**

Run: `swift test --filter ForgeClipCLITests/recentJSONWorksWithSQLiteBackedService`

Expected: FAIL until `SQLiteClipStore` is available from Task 2; if Task 2 is already complete, this may pass and becomes a regression test.

- [ ] **Step 3: Wire main.swift to SQLite**

Update `main.swift` to:

1. Read `FORGECLIP_DATABASE_PATH`.
2. Otherwise call `ForgeClipDatabase.defaultDatabasePath()`.
3. Initialize `SQLiteClipStore(path:)`.
4. Inject it into `ClipService` and `ForgeClipCLI`.
5. Print concise stderr and exit `1` on database open errors.

- [ ] **Step 4: Run CLI tests**

Run: `swift test --filter ForgeClipCLITests`

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add Sources/forgeclip/main.swift Tests/ForgeClipCoreTests/ForgeClipCLITests.swift
git commit -m "feat: use sqlite store in cli runtime"
```

---

### Task 4: Full Validation

**Files:**
- Modify only if validation reveals a defect.

- [ ] **Step 1: Run full test suite**

Run: `swift test`

Expected: PASS with all tests green.

- [ ] **Step 2: Run build**

Run: `swift build`

Expected: PASS and produce `.build/debug/forgeclip`.

- [ ] **Step 3: Run disposable database smoke**

Run:

```bash
rm -rf .local/smoke
mkdir -p .local/smoke
FORGECLIP_DATABASE_PATH=.local/smoke/forgeclip.sqlite .build/debug/forgeclip recent --limit 5 --json
FORGECLIP_DATABASE_PATH=.local/smoke/forgeclip.sqlite .build/debug/forgeclip search error --limit 5 --json
```

Expected: both CLI commands exit `0` and print `[]`.

- [ ] **Step 4: Commit validation fixes if needed**

```bash
git add .
git commit -m "test: validate sqlite persistence"
```

Only create this commit if validation changes files.

---

## Coverage Check

- SQLite/GRDB storage: covered by `SQLiteClipStoreTests`.
- Shared app/CLI store contract: covered because `SQLiteClipStore` conforms to `ClipStore`.
- CLI JSON contract with persisted data: covered by `ForgeClipCLITests`.
- Future app writing path: prepared by `ClipService(record:)` over SQLite.
- UI, ClipboardMonitor, paste simulation, cleanup command, and FTS search: deferred to later slices.
