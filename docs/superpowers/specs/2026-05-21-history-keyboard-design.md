# History Keyboard Interaction Design

## Scope

This slice adds keyboard-driven interaction inside the existing menu bar history window. It covers row selection, up/down selection movement, selected-item paste, selected-item plain paste, and selected-item pin/unpin.

This slice deliberately excludes the global `Command+Shift+V` hotkey, a separate floating `NSPanel`, Accessibility permission onboarding, launch packaging, and visual end-to-end automation. Those remain separate v0.1 follow-ups.

## Architecture

`HistoryMenuModel` becomes the source of truth for selected history row state:

- `selectedItemID`: current selected row id.
- `select(id:)`: select an existing visible item.
- `moveSelection(_:)`: move selection up or down within current `items`.
- `pasteSelected(mode:shouldTriggerPaste:now:)`: paste selected item through existing paste behavior.
- `togglePinnedSelected()`: pin/unpin selected item through existing pin behavior.

The model keeps selection stable after refresh when possible; if the selected item disappears from the current recent/search result, it selects the first visible item.

`MenuBarContentView` renders a selected row highlight, makes rows clickable for selection, and adds keyboard shortcuts on selected-item action buttons:

- Return: paste selected.
- Command+Return: plain paste selected.
- Command+P: pin/unpin selected.
- Arrow movement uses SwiftUI move commands when the menu window has focus.

## Behavior

- Opening or refreshing a non-empty list selects the first visible item if there is no valid selected item.
- Search changes preserve the selected item only if it remains visible.
- Clicking a row selects it.
- Pin/unpin refreshes the list and keeps the acted item selected.
- Keyboard-triggered actions use the selected item and never print clipboard content.

## Testing

Unit coverage targets `HistoryMenuModel`:

- Refresh selects the first item.
- Search dropping the selected item selects the first visible match.
- Moving selection clamps at list boundaries.
- Pasting selected item delegates to `PasteService`.
- Toggling pin on selected item updates state and keeps selection.

Validation:

```bash
swift test --filter HistoryMenuModelTests
swift test
swift build --product ForgeClipApp
```
