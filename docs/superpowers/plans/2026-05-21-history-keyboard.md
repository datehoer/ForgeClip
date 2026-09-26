# History Keyboard Interaction Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add selected-row keyboard actions to the menu bar history window.

**Architecture:** Put selection and selected-item commands in `HistoryMenuModel` for testability, then wire SwiftUI row highlighting, click selection, move commands, and keyboard shortcuts in `MenuBarContentView`.

**Tech Stack:** Swift 6.1, Swift Package Manager, Swift Testing, SwiftUI, existing `ClipService` and `PasteService`.

---

## File Structure

- Modify `Sources/ForgeClipAppSupport/HistoryMenuModel.swift`: add selection state and selected-item actions.
- Modify `Sources/ForgeClipApp/MenuBarContentView.swift`: add selected row rendering and keyboard shortcuts.
- Modify `Tests/ForgeClipCoreTests/HistoryMenuModelTests.swift`: add selection and selected action coverage.

---

## Tasks

### Task 1: History Selection Model

- [ ] Add tests for default selection, search reselection, move clamping, selected paste, and selected pin toggle.
- [ ] Run `swift test --filter HistoryMenuModelTests` and confirm RED.
- [ ] Implement `selectedItemID`, `select`, `moveSelection`, `pasteSelected`, and `togglePinnedSelected`.
- [ ] Run `swift test --filter HistoryMenuModelTests` and confirm PASS.
- [ ] Commit `feat: add history selection model`.

### Task 2: Menu Keyboard UI

- [ ] Add selected row highlight and click-to-select behavior.
- [ ] Add selected-item toolbar buttons with Return, Command+Return, and Command+P shortcuts.
- [ ] Add SwiftUI move command handling for up/down selection.
- [ ] Run `swift build --product ForgeClipApp`.
- [ ] Commit `feat: add history keyboard controls`.

### Task 3: Final Validation And Merge

- [ ] Run `swift test --filter HistoryMenuModelTests`.
- [ ] Run `swift test`.
- [ ] Run `swift build --product ForgeClipApp`.
- [ ] Merge `history-keyboard` back to `main`.
- [ ] Re-run `swift test` and `swift build --product ForgeClipApp` on `main`.
