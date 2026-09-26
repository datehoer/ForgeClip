# History Pin UI Design

## Scope

This slice exposes the existing v0.1 pin/unpin core in the menu bar history UI. Users can pin or unpin a visible history row without switching to the CLI.

This slice deliberately excludes global hotkey registration, keyboard row navigation, Cmd+P behavior, snippet folders, favorites, and any new storage schema.

## Architecture

`HistoryMenuModel` gains `setPinned(id:isPinned:)`, mirroring `ClipService.setPinned`. The method sanitizes errors, returns the updated `ClipItem?`, and refreshes the current recent/search list so UI order and pin state update immediately.

`MenuBarContentView` adds an icon button to each history row. The row uses `pin` for unpinned clips and `pin.fill` for pinned clips; clicking calls `history.setPinned(id:isPinned:)` with the inverse current state.

## Behavior

- Pinning a row sets `isPinned = true`, refreshes the list, and pinned rows sort ahead of unpinned rows through existing `ClipService.recent/search` sorting.
- Unpinning a row sets `isPinned = false` and refreshes the list.
- Missing ids return `nil` and refresh without printing clip content.
- UI only shows icon buttons with tooltips; it does not log previews or full clipboard content.

## Testing

Unit coverage targets `HistoryMenuModel`:

- Pinning an older item refreshes it into the pinned position.
- Unpinning a pinned item refreshes the row state.
- Missing ids return `nil` and do not set a content-bearing error.

Validation:

```bash
swift test --filter HistoryMenuModelTests
swift test
swift build --product ForgeClipApp
```
