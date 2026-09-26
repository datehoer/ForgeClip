# Settings UI Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a macOS Settings window that edits ForgeClip v0.1 settings through the existing settings core.

**Architecture:** Keep validation and persistence in a testable `SettingsEditorModel` in `ForgeClipAppSupport`; keep SwiftUI rendering in the app target. Bootstrap publishes the editor model with other app services, and the menu bar footer opens a standard SwiftUI `Settings` scene.

**Tech Stack:** Swift 6.1, Swift Package Manager, Swift Testing, SwiftUI Settings scene, existing Foundation JSON settings store.

---

## File Structure

- Create `Sources/ForgeClipAppSupport/SettingsEditorModel.swift`: observable draft settings model and validation.
- Modify `Sources/ForgeClipAppSupport/ForgeClipAppBootstrap.swift`: include `SettingsEditorModel` in app services.
- Modify `Sources/ForgeClipApp/ForgeClipAppModel.swift`: publish `settingsEditorModel`.
- Create `Sources/ForgeClipApp/SettingsView.swift`: SwiftUI Settings tabs and controls.
- Modify `Sources/ForgeClipApp/MenuBarContentView.swift`: add settings gear action.
- Modify `Sources/ForgeClipApp/ForgeClipApp.swift`: add `Settings` scene.
- Create `Tests/ForgeClipCoreTests/SettingsEditorModelTests.swift`: model validation and persistence coverage.

---

## Tasks

### Task 1: Settings Editor Model

- [ ] Write `SettingsEditorModelTests` for save, validation failure, and excluded bundle id editing.
- [ ] Run `swift test --filter SettingsEditorModelTests` and confirm RED.
- [ ] Add `SettingsEditorModel` in `ForgeClipAppSupport`.
- [ ] Run `swift test --filter SettingsEditorModelTests` and confirm PASS.
- [ ] Commit `feat: add settings editor model`.

### Task 2: App Bootstrap Wiring

- [ ] Add app services/editor model assertions to existing bootstrap tests.
- [ ] Run targeted bootstrap tests.
- [ ] Update `ForgeClipAppServices`, `ForgeClipAppBootstrap`, and `ForgeClipAppModel` to publish the settings editor.
- [ ] Run targeted bootstrap tests and `swift build --product ForgeClipApp`.
- [ ] Commit `feat: wire settings editor into app services`.

### Task 3: SwiftUI Settings Window

- [ ] Add `SettingsView` with General and Privacy tabs.
- [ ] Add the `Settings` scene to `ForgeClipApp`.
- [ ] Add a gear button in `MonitoringFooterView` that calls `openSettings`.
- [ ] Run `swift build --product ForgeClipApp`.
- [ ] Commit `feat: add settings window`.

### Task 4: Final Validation And Merge

- [ ] Run `swift test --filter SettingsEditorModelTests`.
- [ ] Run `swift test`.
- [ ] Run `swift build --product ForgeClipApp`.
- [ ] Merge `settings-ui` back to `main`.
- [ ] Re-run `swift test` and `swift build --product ForgeClipApp` on `main`.
