# Global Hotkey Panel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the v0.1 global `Command + Shift + V` shortcut that opens a floating history panel.

**Architecture:** Use `KeyboardShortcuts` for global hotkey registration and recorder UI. Keep AppKit window ownership in the `ForgeClipApp` target, while testable panel state lives in `ForgeClipAppSupport`. Reuse `HistoryMenuView` and `HistoryMenuModel` so menu bar and panel history behavior stay identical.

**Tech Stack:** Swift 6.1, SwiftUI, AppKit `NSPanel`, Swift Testing, Swift Package Manager, `KeyboardShortcuts` 1.15.x.

---

### Task 1: Add KeyboardShortcuts Dependency

**Files:**
- Modify: `Package.swift`
- Modify: `Package.resolved`
- Create: `Sources/ForgeClipApp/KeyboardShortcutNames.swift`

- [ ] **Step 1: Add the SwiftPM dependency**

Modify `Package.swift` so the dependency and App target look like this:

```swift
dependencies: [
    .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.5.0"),
    .package(url: "https://github.com/sindresorhus/KeyboardShortcuts.git", .upToNextMinor(from: "1.15.0"))
],
```

```swift
.executableTarget(
    name: "ForgeClipApp",
    dependencies: [
        "ForgeClipCore",
        "ForgeClipAppSupport",
        .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts")
    ]
),
```

- [ ] **Step 2: Define the global shortcut name**

Create `Sources/ForgeClipApp/KeyboardShortcutNames.swift`:

```swift
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let showHistoryPanel = Self(
        "showHistoryPanel",
        default: .init(.v, modifiers: [.command, .shift])
    )
}
```

- [ ] **Step 3: Resolve dependencies**

Run:

```bash
export https_proxy=http://127.0.0.1:7890 http_proxy=http://127.0.0.1:7890 all_proxy=http://127.0.0.1:7890 no_proxy=
swift package resolve
```

Expected: `Package.resolved` gains a `keyboardshortcuts` pin at version `1.15.0`.

- [ ] **Step 4: Verify App target still builds**

Run:

```bash
swift build --product ForgeClipApp
```

Expected: build succeeds.

- [ ] **Step 5: Commit**

```bash
git add Package.swift Package.resolved Sources/ForgeClipApp/KeyboardShortcutNames.swift
git commit -m "build: add keyboard shortcuts dependency"
```

### Task 2: Add Testable Panel State Model

**Files:**
- Create: `Sources/ForgeClipAppSupport/HistoryPanelModel.swift`
- Create: `Tests/ForgeClipCoreTests/HistoryPanelModelTests.swift`

- [ ] **Step 1: Write failing tests**

Create `Tests/ForgeClipCoreTests/HistoryPanelModelTests.swift`:

```swift
import ForgeClipAppSupport
import Testing

@MainActor
struct HistoryPanelModelTests {
    @Test func showRefreshesHistoryAndRequestsSearchFocus() {
        var refreshCount = 0
        let model = HistoryPanelModel {
            refreshCount += 1
        }

        model.show()

        #expect(model.isPresented)
        #expect(model.searchFocusRequestID == 1)
        #expect(refreshCount == 1)
    }

    @Test func showWhilePresentedRefreshesAndRequestsFocusAgain() {
        var refreshCount = 0
        let model = HistoryPanelModel {
            refreshCount += 1
        }

        model.show()
        model.show()

        #expect(model.isPresented)
        #expect(model.searchFocusRequestID == 2)
        #expect(refreshCount == 2)
    }

    @Test func toggleShowsThenHidesWithoutRefreshingOnHide() {
        var refreshCount = 0
        let model = HistoryPanelModel {
            refreshCount += 1
        }

        model.toggle()
        model.toggle()

        #expect(!model.isPresented)
        #expect(model.searchFocusRequestID == 1)
        #expect(refreshCount == 1)
    }

    @Test func hideClearsPresentedState() {
        let model = HistoryPanelModel {}

        model.show()
        model.hide()

        #expect(!model.isPresented)
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
swift test --filter HistoryPanelModelTests
```

Expected: fail because `HistoryPanelModel` does not exist.

- [ ] **Step 3: Implement the model**

Create `Sources/ForgeClipAppSupport/HistoryPanelModel.swift`:

```swift
import Foundation

@MainActor
public final class HistoryPanelModel: ObservableObject {
    @Published public private(set) var isPresented: Bool = false
    @Published public private(set) var searchFocusRequestID: Int = 0

    private let refreshHistory: () -> Void

    public init(refreshHistory: @escaping () -> Void) {
        self.refreshHistory = refreshHistory
    }

    public func show() {
        refreshHistory()
        searchFocusRequestID += 1
        isPresented = true
    }

    public func hide() {
        isPresented = false
    }

    public func toggle() {
        if isPresented {
            hide()
        } else {
            show()
        }
    }
}
```

- [ ] **Step 4: Run focused tests**

Run:

```bash
swift test --filter HistoryPanelModelTests
```

Expected: 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/ForgeClipAppSupport/HistoryPanelModel.swift Tests/ForgeClipCoreTests/HistoryPanelModelTests.swift
git commit -m "feat: add history panel state model"
```

### Task 3: Make History View Panel-Aware

**Files:**
- Modify: `Sources/ForgeClipApp/MenuBarContentView.swift`

- [ ] **Step 1: Update `HistoryMenuView` API**

Change the `HistoryMenuView` declaration from private to internal and add panel hooks:

```swift
struct HistoryMenuView: View {
    @ObservedObject var history: HistoryMenuModel
    var closeAction: (() -> Void)? = nil
    var beforePasteAction: (() -> Void)? = nil
    var focusSearchRequestID: Int = 0
    @State private var searchText: String = ""
    @FocusState private var isSearchFocused: Bool
```

- [ ] **Step 2: Route selected paste through a helper**

Replace direct selected paste button actions with:

```swift
Button {
    pasteSelected(mode: .normal)
} label: {
    Label("Paste Selected", systemImage: "doc.on.clipboard")
        .labelStyle(.iconOnly)
}
```

```swift
Button {
    pasteSelected(mode: .plainText)
} label: {
    Label("Paste Selected Plain", systemImage: "textformat")
        .labelStyle(.iconOnly)
}
```

Add helpers inside `HistoryMenuView`:

```swift
private func pasteSelected(mode: PasteMode) {
    beforePasteAction?()
    history.pasteSelected(mode: mode)
}

private func pasteItem(id: String, mode: PasteMode) {
    beforePasteAction?()
    history.paste(id: id, mode: mode)
}
```

- [ ] **Step 3: Route row paste through the helper**

Update row closures:

```swift
pasteAction: {
    pasteItem(id: item.id, mode: .normal)
},
pastePlainAction: {
    pasteItem(id: item.id, mode: .plainText)
}
```

- [ ] **Step 4: Add search focus button and focus binding**

Add this button in the header before refresh:

```swift
Button {
    focusSearch()
} label: {
    Label("Focus Search", systemImage: "magnifyingglass")
        .labelStyle(.iconOnly)
}
.buttonStyle(.borderless)
.keyboardShortcut("f", modifiers: .command)
.help("Focus Search")
```

Update the search field:

```swift
TextField("Search history", text: $searchText)
    .textFieldStyle(.roundedBorder)
    .focused($isSearchFocused)
    .onChange(of: searchText) { _, value in
        history.updateQuery(value)
    }
```

Add:

```swift
private func focusSearch() {
    DispatchQueue.main.async {
        isSearchFocused = true
    }
}
```

- [ ] **Step 5: Add panel close and focus triggers**

Add modifiers to the outer `VStack` chain:

```swift
.onExitCommand {
    closeAction?()
}
.onChange(of: focusSearchRequestID) { _, _ in
    focusSearch()
}
```

Update `.onAppear`:

```swift
.onAppear {
    if searchText != history.query {
        searchText = history.query
    }
    history.refresh()
    if focusSearchRequestID > 0 {
        focusSearch()
    }
}
```

- [ ] **Step 6: Verify existing history tests**

Run:

```bash
swift test --filter HistoryMenuModelTests
swift build --product ForgeClipApp
```

Expected: history tests and App build pass.

- [ ] **Step 7: Commit**

```bash
git add Sources/ForgeClipApp/MenuBarContentView.swift
git commit -m "feat: prepare history view for panel use"
```

### Task 4: Add Floating Panel Controller And Hotkey Listener

**Files:**
- Create: `Sources/ForgeClipApp/HistoryPanelController.swift`
- Modify: `Sources/ForgeClipApp/ForgeClipAppModel.swift`

- [ ] **Step 1: Add the panel controller**

Create `Sources/ForgeClipApp/HistoryPanelController.swift`:

```swift
import AppKit
import ForgeClipAppSupport
import SwiftUI

@MainActor
final class HistoryPanelController: NSObject, NSWindowDelegate {
    private let history: HistoryMenuModel
    private let panelModel: HistoryPanelModel
    private var panel: NSPanel?

    init(history: HistoryMenuModel, panelModel: HistoryPanelModel) {
        self.history = history
        self.panelModel = panelModel
    }

    func toggle() {
        if panelModel.isPresented {
            hide()
        } else {
            show()
        }
    }

    func show() {
        panelModel.show()
        let panel = panel ?? makePanel()
        panel.center()
        panel.orderFrontRegardless()
    }

    func hide() {
        panelModel.hide()
        panel?.orderOut(nil)
    }

    func windowWillClose(_ notification: Notification) {
        panelModel.hide()
    }

    private func makePanel() -> NSPanel {
        let rootView = HistoryPanelRootView(
            history: history,
            panelModel: panelModel,
            closeAction: { [weak self] in
                self?.hide()
            },
            beforePasteAction: { [weak self] in
                self?.hide()
            }
        )

        let hostingController = NSHostingController(rootView: rootView)
        let panel = HistoryPanelWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 520),
            styleMask: [.nonactivatingPanel, .titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = "ForgeClip History"
        panel.contentViewController = hostingController
        panel.delegate = self
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false

        self.panel = panel
        return panel
    }
}

private final class HistoryPanelWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private struct HistoryPanelRootView: View {
    @ObservedObject var history: HistoryMenuModel
    @ObservedObject var panelModel: HistoryPanelModel
    var closeAction: () -> Void
    var beforePasteAction: () -> Void

    var body: some View {
        HistoryMenuView(
            history: history,
            closeAction: closeAction,
            beforePasteAction: beforePasteAction,
            focusSearchRequestID: panelModel.searchFocusRequestID
        )
        .padding(14)
        .frame(width: 420, height: 520)
    }
}
```

- [ ] **Step 2: Wire the panel into the App model**

Modify `Sources/ForgeClipApp/ForgeClipAppModel.swift`:

```swift
import KeyboardShortcuts
```

Add properties:

```swift
@Published private(set) var historyPanelModel: HistoryPanelModel?

private var historyPanelController: HistoryPanelController?
private var hotkeyTask: Task<Void, Never>?
```

After `settingsEditorModel = services.settingsEditorModel`, add:

```swift
let panelModel = HistoryPanelModel {
    services.historyMenuModel.refresh()
}
historyPanelModel = panelModel
historyPanelController = HistoryPanelController(
    history: services.historyMenuModel,
    panelModel: panelModel
)
startHotkeyListener()
```

Add methods:

```swift
func toggleHistoryPanel() {
    guard let historyPanelController else {
        startupError = "History panel unavailable"
        return
    }

    historyPanelController.toggle()
}

private func startHotkeyListener() {
    hotkeyTask?.cancel()
    hotkeyTask = Task { [weak self] in
        for await event in KeyboardShortcuts.events(for: .showHistoryPanel) where event == .keyUp {
            await self?.toggleHistoryPanel()
        }
    }
}
```

- [ ] **Step 3: Build App target**

Run:

```bash
swift build --product ForgeClipApp
```

Expected: build succeeds.

- [ ] **Step 4: Commit**

```bash
git add Sources/ForgeClipApp/HistoryPanelController.swift Sources/ForgeClipApp/ForgeClipAppModel.swift
git commit -m "feat: add global history panel controller"
```

### Task 5: Add Settings Recorder

**Files:**
- Modify: `Sources/ForgeClipApp/SettingsView.swift`

- [ ] **Step 1: Import KeyboardShortcuts**

At the top of `SettingsView.swift`:

```swift
import KeyboardShortcuts
```

- [ ] **Step 2: Replace read-only hotkey text with recorder**

Replace the `Section("Hotkey")` body with:

```swift
Section("Hotkey") {
    KeyboardShortcuts.Recorder("Show history panel:", name: .showHistoryPanel)
}
```

- [ ] **Step 3: Build App target**

Run:

```bash
swift build --product ForgeClipApp
```

Expected: build succeeds.

- [ ] **Step 4: Commit**

```bash
git add Sources/ForgeClipApp/SettingsView.swift
git commit -m "feat: add hotkey recorder setting"
```

### Task 6: Final Validation And Merge

**Files:**
- Validate all changed files.

- [ ] **Step 1: Run focused tests**

Run:

```bash
swift test --filter HistoryPanelModelTests
swift test --filter HistoryMenuModelTests
```

Expected: focused tests pass.

- [ ] **Step 2: Run full tests**

Run:

```bash
swift test
```

Expected: all tests pass.

- [ ] **Step 3: Build App target**

Run:

```bash
swift build --product ForgeClipApp
```

Expected: build succeeds.

- [ ] **Step 4: Check Git state**

Run:

```bash
git status --short
git log --oneline --decorate -8
```

Expected: worktree clean, latest commits on `global-hotkey-panel`.

- [ ] **Step 5: Merge locally**

From `<project-root>`:

```bash
git merge global-hotkey-panel
swift test
swift build --product ForgeClipApp
git worktree remove .worktrees/global-hotkey-panel
git branch -d global-hotkey-panel
```

Expected: `main` contains the feature, tests/build pass on the merged result, and the feature worktree is removed.

---

## Self-Review

- Spec coverage: Tasks cover dependency, shortcut name, global listener, non-activating panel, shared history view, search focus, Esc close, settings recorder, tests, build, merge.
- Incomplete-marker scan: passed.
- Type consistency: `HistoryPanelModel`, `HistoryPanelController`, `HistoryMenuView`, and `.showHistoryPanel` names are consistent across tasks.
