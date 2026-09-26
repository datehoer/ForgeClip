# Global Hotkey Panel Design

## Scope

This slice implements the v0.1 P0 path for opening clipboard history from a global keyboard shortcut. It covers:

- Default global shortcut `Command + Shift + V`.
- A lightweight non-activating floating history panel backed by `NSPanel` and SwiftUI.
- Reuse of the existing history list, search, selected-row, paste, plain-paste, and pin actions.
- Settings UI for recording the shortcut with the `KeyboardShortcuts` recorder.

This slice does not add AI, image history, rich text history, cloud sync, plugin systems, or local HTTP/Unix socket agent APIs.

## Requirements

- Pressing the global shortcut opens the history panel when ForgeClip is running.
- Pressing the global shortcut again toggles the panel closed.
- Opening the panel refreshes history before display.
- `Esc` closes the panel.
- The panel keeps the existing keyboard actions: up/down selection, `Enter` paste, `Command + Enter` plain paste, and `Command + P` pin toggle.
- `Command + F` focuses search in the panel.
- The settings window exposes a native shortcut recorder for the global history shortcut.
- Menu bar history remains available and uses the same model behavior.

## Architecture

Use the `KeyboardShortcuts` Swift package for global hotkey registration because the PRD names it and it provides a native SwiftUI recorder. Pin to the 1.15 minor line because it provides the needed async event stream and recorder APIs while compiling under the current Command Line Tools environment. Define one shortcut name: `showHistoryPanel`, with a default shortcut of `Command + Shift + V`.

Add App-layer panel ownership instead of putting AppKit panel code into `ForgeClipAppSupport`. `HistoryPanelController` will own a non-activating `NSPanel`, host `HistoryMenuView` in an `NSHostingController`, and provide `show`, `hide`, and `toggle` methods. `ForgeClipAppModel` will create the panel controller after bootstrap and listen for `KeyboardShortcuts.events(for: .showHistoryPanel)` on key-up.

Keep history behavior centralized in `HistoryMenuModel`. `HistoryMenuView` will be made reusable by both menu bar and panel contexts. It will accept an optional `closeAction`, an optional `beforePasteAction`, and a focus trigger so the panel can close on `Esc`, hide before panel-driven paste, and focus search on open or `Command + F`.

## Data Flow

1. App startup bootstraps storage, polling, settings, and the shared `HistoryMenuModel`.
2. `ForgeClipAppModel` creates `HistoryPanelController(history:)`.
3. `KeyboardShortcuts` emits `.keyUp` for `showHistoryPanel`.
4. `ForgeClipAppModel.toggleHistoryPanel()` calls `history.refresh()` and asks the controller to show or hide.
5. The panel hosts `HistoryMenuView(history:closeAction:beforePasteAction:focusSearchRequestID:)`.
6. Panel paste actions hide the panel before calling `HistoryMenuModel`, so the later paste trigger targets the previously active app instead of the ForgeClip search field.
7. Pasting still flows through `HistoryMenuModel` into `PasteService`, preserving current metadata updates and tests.

## Error Handling

- Startup errors remain shown in the menu bar fallback view.
- If the global shortcut fires before bootstrap succeeds, `toggleHistoryPanel()` records a sanitized startup error and returns without showing a panel.
- If history loading fails, the existing `HistoryMenuModel.lastErrorMessage` path displays the sanitized error.
- Panel close should not stop clipboard monitoring.
- The panel should not call `NSApp.activate`; it should use a non-activating panel so the previous application remains the paste target.

## Testing

Unit-test the reusable, non-AppKit panel state in `ForgeClipAppSupport` with a small model that tracks `isPresented`, increments a search-focus request token, and invokes a refresh closure when showing. This gives deterministic coverage for toggle/show/hide/focus behavior without launching AppKit windows in CI.

Keep `HistoryMenuModelTests` as coverage for selected-row paste and pin. Add build validation for `ForgeClipApp` to cover `KeyboardShortcuts`, `NSPanel`, and SwiftUI integration.

Manual validation later should run the app, press `Command + Shift + V`, verify the panel appears quickly, search focuses, `Esc` closes it, and no sensitive clipboard content is printed to logs.

## Alternatives Considered

- Use Carbon `RegisterEventHotKey` directly. This avoids a dependency but adds more AppKit/Carbon glue and no native recorder UI. Rejected for v0.1 because the PRD recommends `KeyboardShortcuts`.
- Make `MenuBarExtra` the only history surface. This keeps code simpler but fails the PRD requirement for shortcut-driven floating panel access.
- Build a separate panel list implementation. This risks diverging behavior from the menu bar history and duplicates paste/pin/search logic. Rejected in favor of reusing `HistoryMenuView`.
