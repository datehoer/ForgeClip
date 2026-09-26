# Settings Core Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add durable settings, configurable exclusion, max-history cleanup, and CLI delete/clear commands for ForgeClip v0.1.

**Architecture:** Put settings and cleanup contracts in `ForgeClipCore` so app and CLI share behavior. Use a local JSON settings store and keep cleanup in `ClipService` over the existing `ClipStore` abstraction, adding only a focused `delete(id:)` store operation.

**Tech Stack:** Swift 6.1, Swift Package Manager, Swift Testing, Foundation JSON encoding, existing GRDB SQLite store.

---

## File Structure

- Create `Sources/ForgeClipCore/ForgeClipSettings.swift`: settings model, defaults, default settings path.
- Create `Sources/ForgeClipCore/SettingsService.swift`: store protocol, JSON store, cached settings service, settings-backed exclusion checker.
- Modify `Sources/ForgeClipCore/ForgeClipDatabase.swift`: expose shared Application Support directory helper.
- Modify `Sources/ForgeClipCore/ClipStore.swift`: add `delete(id:)`.
- Modify `Sources/ForgeClipCore/SQLiteClipStore.swift`: implement `delete(id:)`.
- Modify `Sources/ForgeClipCore/ClipService.swift`: add `maxHistoryCount`, automatic cleanup, manual delete/clear.
- Modify `Sources/ForgeClipCore/ForgeClipCLI.swift`: add `delete` and `clear`.
- Modify `Sources/ForgeClipAppSupport/ForgeClipAppBootstrap.swift`: wire settings into app services.
- Create `Tests/ForgeClipCoreTests/SettingsServiceTests.swift`.
- Modify `Tests/ForgeClipCoreTests/ClipServiceTests.swift`.
- Modify `Tests/ForgeClipCoreTests/SQLiteClipStoreTests.swift`.
- Modify `Tests/ForgeClipCoreTests/ForgeClipCLITests.swift`.
- Modify `Tests/ForgeClipCoreTests/ClipboardPollingRunnerTests.swift`.

---

## Tasks

### Task 1: Settings Model And Store

- [ ] Write `SettingsServiceTests` for missing-file defaults, save/load roundtrip, and settings-backed default/user exclusions.
- [ ] Run `swift test --filter SettingsServiceTests` and confirm RED.
- [ ] Add `ForgeClipSettings`, `SettingsStoring`, `JSONSettingsStore`, `SettingsService`, and `SettingsAppExclusionChecker`.
- [ ] Run `swift test --filter SettingsServiceTests` and confirm PASS.
- [ ] Commit `feat: add settings service core`.

### Task 2: Clip Cleanup And Store Deletion

- [ ] Add tests for `ClipService.delete`, `ClipService.clear`, automatic max-history cleanup, and pinned cleanup protection.
- [ ] Add SQLite deletion persistence coverage.
- [ ] Run focused tests and confirm RED.
- [ ] Add `ClipStore.delete(id:)`, SQLite/InMemory implementations, and cleanup methods in `ClipService`.
- [ ] Run focused tests and confirm PASS.
- [ ] Commit `feat: add clip cleanup core`.

### Task 3: CLI Delete And Clear

- [ ] Add CLI tests for `delete`, `clear`, `clear --include-pinned`, `clear --older-than 30d`, and JSON count output.
- [ ] Run `swift test --filter ForgeClipCLITests` and confirm RED.
- [ ] Implement command parsing, duration parsing, sanitized count output, and usage text.
- [ ] Run `swift test --filter ForgeClipCLITests` and confirm PASS.
- [ ] Commit `feat: add clipboard history cleanup cli`.

### Task 4: Bootstrap Settings Wiring

- [ ] Add bootstrap test using a temp settings path with custom max-history and excluded bundle id.
- [ ] Run targeted bootstrap test and confirm RED.
- [ ] Update `ForgeClipAppServices` and `makeAppServices` to include `SettingsService`, settings-backed `ClipProcessor`, settings-backed exclusion, and `ClipService(maxHistoryCount:)`.
- [ ] Run targeted bootstrap test and confirm PASS.
- [ ] Commit `feat: wire app settings service`.

### Task 5: Final Validation And Merge

- [ ] Run `swift test --filter SettingsServiceTests`.
- [ ] Run `swift test --filter ClipServiceTests`.
- [ ] Run `swift test --filter ForgeClipCLITests`.
- [ ] Run `swift test`.
- [ ] Run `swift build --product ForgeClipApp`.
- [ ] Merge `settings-core` back to `main`.
- [ ] Re-run `swift test` and `swift build --product ForgeClipApp` on `main`.
