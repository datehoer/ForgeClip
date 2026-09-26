# Stitch UI Refresh Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Refresh the ForgeClip v0.1 menu bar window, global history panel, and settings window to match the approved Stitch direction without expanding into post-v0.1 product features.

**Architecture:** Keep existing app/core contracts intact. Add small SwiftUI presentation helpers in the `ForgeClipApp` target, extend `HistoryMenuItem` only enough to support detail preview, and reuse `HistoryMenuModel` for both compact and panel layouts.

**Tech Stack:** SwiftUI, AppKit `NSPanel`, KeyboardShortcuts, existing ForgeClipCore and ForgeClipAppSupport modules.

---

### Task 1: Add UI Data Needed For Detail Preview

**Files:**
- Modify: `Sources/ForgeClipAppSupport/HistoryMenuModel.swift`
- Test: `Tests/ForgeClipCoreTests/HistoryMenuModelTests.swift`

- [ ] **Step 1: Add a failing test that menu items expose full content**

Add this assertion to `refreshLoadsRecentClipsAsMenuItems()` after the existing preview assertions:

```swift
#expect(fixture.model.items[0].content == "swift build --product ForgeClipApp")
```

- [ ] **Step 2: Run the focused test and verify it fails**

Run:

```bash
swift test --filter HistoryMenuModelTests/refreshLoadsRecentClipsAsMenuItems
```

Expected: build fails because `HistoryMenuItem` has no `content` member.

- [ ] **Step 3: Add `content` to `HistoryMenuItem`**

In `HistoryMenuItem`, add:

```swift
public var content: String
```

Set it in `init(clip:)`:

```swift
content = clip.content
```

- [ ] **Step 4: Run the focused test and verify it passes**

Run:

```bash
swift test --filter HistoryMenuModelTests/refreshLoadsRecentClipsAsMenuItems
```

Expected: PASS.

### Task 2: Add Shared SwiftUI Styling Helpers

**Files:**
- Create: `Sources/ForgeClipApp/ForgeClipStyle.swift`

- [ ] **Step 1: Create the style helper file**

Create `ForgeClipStyle.swift` with:

```swift
import SwiftUI

enum ForgeClipStyle {
    static let primary = Color(red: 0.0, green: 0.35, blue: 0.74)
    static let primaryBright = Color(red: 0.0, green: 0.44, blue: 0.92)
    static let surface = Color(nsColor: .windowBackgroundColor)
    static let surfaceLow = Color(nsColor: .controlBackgroundColor)
    static let surfaceHigh = Color(nsColor: .textBackgroundColor)
    static let outline = Color(nsColor: .separatorColor)
    static let textSecondary = Color.secondary
    static let pinned = Color(red: 0.82, green: 0.58, blue: 0.0)
    static let success = Color(red: 0.0, green: 0.55, blue: 0.32)
    static let danger = Color(red: 0.73, green: 0.10, blue: 0.10)
}

extension ClipContentTypeVisual {
    static func forLabel(_ label: String, isPinned: Bool = false) -> ClipContentTypeVisual {
        if isPinned {
            return .init(systemImage: "pin.fill", tint: ForgeClipStyle.pinned)
        }

        switch label.lowercased() {
        case "code", "shell":
            return .init(systemImage: "terminal", tint: ForgeClipStyle.primary)
        case "url":
            return .init(systemImage: "link", tint: ForgeClipStyle.primaryBright)
        case "json":
            return .init(systemImage: "curlybraces", tint: ForgeClipStyle.primary)
        case "log":
            return .init(systemImage: "exclamationmark.triangle", tint: ForgeClipStyle.danger)
        case "prompt":
            return .init(systemImage: "text.bubble", tint: ForgeClipStyle.primary)
        default:
            return .init(systemImage: "text.alignleft", tint: ForgeClipStyle.textSecondary)
        }
    }
}

struct ClipContentTypeVisual {
    var systemImage: String
    var tint: Color
}
```

- [ ] **Step 2: Build to verify the helper compiles**

Run:

```bash
swift build --product ForgeClipApp
```

Expected: PASS.

### Task 3: Refresh Compact Menu Bar UI

**Files:**
- Modify: `Sources/ForgeClipApp/MenuBarContentView.swift`

- [ ] **Step 1: Replace the compact header, search field, rows, and footer styling**

Keep all existing action wiring. Update the visual structure to match `forgeclip_menubar_menu`: brand header, recessed search field, compact rows with badges and icon actions, and a monitoring footer.

- [ ] **Step 2: Build the app**

Run:

```bash
swift build --product ForgeClipApp
```

Expected: PASS.

### Task 4: Add Split Global History Panel UI

**Files:**
- Modify: `Sources/ForgeClipApp/HistoryPanelController.swift`
- Modify: `Sources/ForgeClipApp/ForgeClipAppModel.swift`

- [ ] **Step 1: Pass runner and database path to the panel controller**

Update `HistoryPanelController` to receive `ClipboardPollingRunner` and `databasePath` so the panel can show status.

- [ ] **Step 2: Replace the panel root with a split-view layout**

Render sidebar, search/filter header, selected list, detail pane, and status bar. Keep `HistoryMenuModel` as the source of truth for search, selection, pin, and paste.

- [ ] **Step 3: Build the app**

Run:

```bash
swift build --product ForgeClipApp
```

Expected: PASS.

### Task 5: Refresh Settings UI

**Files:**
- Modify: `Sources/ForgeClipApp/SettingsView.swift`

- [ ] **Step 1: Replace the settings window layout**

Use a centered segmented-style header and row-based setting sections. Keep existing `SettingsEditorModel` bindings, `KeyboardShortcuts.Recorder`, Save, and Reload.

- [ ] **Step 2: Build the app**

Run:

```bash
swift build --product ForgeClipApp
```

Expected: PASS.

### Task 6: Full Validation And Bundle Smoke

**Files:**
- No new source files.

- [ ] **Step 1: Run tests**

Run:

```bash
swift test
```

Expected: all tests pass.

- [ ] **Step 2: Build both products**

Run:

```bash
swift build --product ForgeClipApp
swift build --product forgeclip
```

Expected: both builds pass.

- [ ] **Step 3: Build app bundle**

Run:

```bash
scripts/build-app-bundle.sh
```

Expected: `.build/app/ForgeClip.app` is created.

- [ ] **Step 4: Manual UI smoke**

Launch the bundled app, copy a safe sample string, open `Command + Shift + V`, and capture sanitized screenshots under `.local/stitch-ui-refresh/`.

Expected: menu/panel/settings reflect Stitch direction, search stays focused, no sensitive clipboard data appears in screenshots or logs.
