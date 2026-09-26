# History Pin UI Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let users pin and unpin clipboard history items from the menu bar history list.

**Architecture:** Add pin orchestration to `HistoryMenuModel` over existing `ClipService.setPinned`, then expose it in `HistoryClipRow` as an icon action. Keep storage, sorting, and cleanup semantics in existing core services.

**Tech Stack:** Swift 6.1, Swift Package Manager, Swift Testing, SwiftUI, existing SQLite-backed ClipService.

---

## File Structure

- Modify `Sources/ForgeClipAppSupport/HistoryMenuModel.swift`: add `setPinned(id:isPinned:)`.
- Modify `Sources/ForgeClipApp/MenuBarContentView.swift`: add row pin/unpin button and action wiring.
- Modify `Tests/ForgeClipCoreTests/HistoryMenuModelTests.swift`: add pin/unpin/missing-id coverage.

---

## Tasks

### Task 1: History Model Pin Behavior

- [ ] Write failing tests in `HistoryMenuModelTests`.
- [ ] Run `swift test --filter HistoryMenuModelTests` and confirm RED.
- [ ] Implement `HistoryMenuModel.setPinned(id:isPinned:)`.
- [ ] Run `swift test --filter HistoryMenuModelTests` and confirm PASS.
- [ ] Commit `feat: add history pin model action`.

### Task 2: Menu Row Pin Button

- [ ] Add pin action wiring from `HistoryMenuView` to `HistoryClipRow`.
- [ ] Add a pin/unpin icon button with tooltip in `HistoryClipRow`.
- [ ] Run `swift build --product ForgeClipApp`.
- [ ] Commit `feat: add menu pin controls`.

### Task 3: Final Validation And Merge

- [ ] Run `swift test --filter HistoryMenuModelTests`.
- [ ] Run `swift test`.
- [ ] Run `swift build --product ForgeClipApp`.
- [ ] Merge `history-pin-ui` back to `main`.
- [ ] Re-run `swift test` and `swift build --product ForgeClipApp` on `main`.
