# PasteService Design

## Scope

This slice adds the testable paste core for ForgeClip v0.1. It lets future UI and hotkey flows select a stored clip, write its text back to the system pasteboard, optionally trigger Cmd+V, and update paste metadata on the stored clip.

This slice deliberately excludes the history panel UI, keyboard shortcut registration, Accessibility permission onboarding, retries for app-specific paste failures, rich text, images, and launch packaging. Those pieces can depend on this service later.

## Architecture

New code stays in `ForgeClipCore` so app UI, CLI, and tests can share the same paste behavior:

- `PasteService.swift`: orchestration for selecting a clip, writing text, optional paste triggering, and paste stats.
- `SystemPasteAdapters.swift`: AppKit/CoreGraphics adapters for writing `NSPasteboard.general` and posting Cmd+V.
- Tests in `PasteServiceTests.swift`: fake writer and trigger coverage, no live pasteboard or keyboard events.

`ClipService` gains one focused method:

- `recordPaste(id:now:) throws -> ClipItem?`: fetches a clip, increments `pasteCount`, sets `lastPastedAt`, updates `updatedAt`, saves it, and returns the updated clip.

`PasteService` depends on `ClipService`, `PasteboardWriting`, and `PasteTriggering`. It does not read or print clipboard content outside the selected clip object already held by storage.

## Behavior

`PasteService.paste(id:mode:now:)`:

1. Fetches the clip by id through `ClipService`.
2. Returns `.missingClip(id)` if not found and does not touch pasteboard or trigger.
3. Writes the clip's plain text content to `PasteboardWriting`.
4. Updates paste metadata through `ClipService.recordPaste`.
5. If mode is `.writeAndTrigger`, calls `PasteTriggering.triggerPaste()`.
6. Returns `.pasted(ClipItem)` with the updated metadata.

For v0.1, `.normal` and `.plainText` both write the stored plain text. The mode remains explicit so UI can preserve Enter vs Cmd+Enter semantics from the PRD.

## AppKit Adapters

`SystemPasteboardWriter` uses `NSPasteboard.clearContents()` followed by `setString(_:forType: .string)`. If `setString` returns false, it throws a write failure without including clipboard content in the error.

`SystemPasteTrigger` posts Cmd+V keyDown/keyUp through CoreGraphics. Accessibility permission prompting is deferred; failures around target apps are handled later by exposing a write-only mode in UI.

## Error Handling

Errors are structural and sanitized:

- `missingClip(id:)`
- `pasteboardWriteFailed`

Storage errors bubble up from `ClipService`/`ClipStore`. No error message includes clip content.

## Testing

Required coverage:

- Missing clip does not write or trigger.
- Write-only mode writes selected content and updates `pasteCount` / `lastPastedAt`.
- Trigger mode writes selected content, updates stats, and calls the paste trigger exactly once.
- Plain-text mode preserves the stored text path for future UI differentiation.
- SQLite-backed service persists paste metadata across reopen.
- System adapters compile on macOS.

## Validation

Targeted validation:

```bash
swift test --filter PasteServiceTests
```

Full validation:

```bash
swift test
swift build
swift build --product ForgeClipApp
```

