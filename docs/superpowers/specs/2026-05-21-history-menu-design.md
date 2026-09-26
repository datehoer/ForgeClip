# History Menu Design

## Scope

This slice adds the first usable ForgeClip menu bar history surface for v0.1. The menu shows recent text clips, filters them with the existing `ClipService.search`, and lets the user write a selected item back to the pasteboard with normal or plain-text paste.

This slice deliberately excludes an independent floating `NSPanel`, global shortcuts, keyboard row navigation, rich text, images, AI actions, local model features, agent APIs, sync, and packaging polish. It uses the existing menu bar app and services already built in earlier slices.

## Architecture

The UI should not query SQLite directly. A new `HistoryMenuModel` in `ForgeClipAppSupport` adapts `ClipService` and `PasteService` into a SwiftUI-friendly, sanitized presentation model:

- `HistoryMenuItem`: id, preview, type label, source label, counts, pinned state, timestamps.
- `HistoryMenuModel`: loads recent clips, applies search text, invokes `PasteService`, refreshes paste counts, and stores sanitized error strings.

`ForgeClipAppBootstrap` gains `makeAppServices(databasePath:scheduler:pasteboardWriter:pasteTrigger:)` so the app creates one shared `ClipService` for monitoring, history, and paste metadata updates. The existing `makePollingRunner` remains for focused tests.

`ForgeClipAppModel` owns the app services and exposes the history model to `MenuBarContentView`. `MenuBarContentView` switches the menu bar extra to a compact window-style view so it can host a search field and scrollable rows without introducing a separate panel class.

## Behavior

- Opening the menu refreshes the current history list.
- Empty search shows the top 10 recent clips from `ClipService.recent(limit:)`.
- Non-empty search shows the top 10 `ClipService.search(query:limit:)` results.
- Each row displays a collapsed, truncated text preview, content type, source app or bundle id, copy count, paste count, and pinned state.
- The row paste button calls `PasteService.paste(id:mode:.normal, shouldTriggerPaste:true)`.
- The row plain-text button calls `PasteService.paste(id:mode:.plainText, shouldTriggerPaste:true)`.
- After a successful paste, the model refreshes so paste metadata is visible.
- Errors are sanitized by type and never include clipboard content.

## Testing

Targeted unit coverage:

- Recent refresh maps stored clips into menu items in existing service sort order.
- Search query uses the same `ClipService.search` contract as CLI/core.
- Paste actions delegate to `PasteService`, preserve mode, and refresh paste counts.
- Bootstrap can create the combined polling/history services with a SQLite database path.

Validation commands:

```bash
swift test --filter HistoryMenuModelTests
swift test --filter ClipboardPollingRunnerTests/bootstrapCreatesAppServicesWithHistoryMenuModel
swift test
swift build --product ForgeClipApp
```
