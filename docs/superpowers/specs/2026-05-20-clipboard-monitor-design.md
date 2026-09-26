# ClipboardMonitor Design

## Scope

This slice adds the testable clipboard-listening core for ForgeClip v0.1. It covers text-only pasteboard polling with `changeCount`, source app metadata capture, excluded app checks, and forwarding accepted text into the existing `ClipService` + SQLite-ready storage path.

This slice deliberately excludes the SwiftUI menu bar app, app lifecycle timer wiring, global hotkey, paste simulation, settings persistence for exclusions, AI actions, rich text, and image history. Those features can depend on this monitor without changing its core behavior.

## Architecture

New files stay inside `ForgeClipCore` so the future app and tests share one implementation:

- `SourceApplication.swift`: small value model for the foreground app name and bundle id.
- `ClipboardMonitor.swift`: polling state machine plus protocols for pasteboard, foreground app, and app exclusion checks.
- `SystemClipboardAdapters.swift`: AppKit-backed adapters for `NSPasteboard.general` and `NSWorkspace.shared.frontmostApplication`.
- `ClipboardMonitorTests.swift`: Swift Testing coverage with fakes, no live pasteboard mutation.

`ClipboardMonitor` owns only the last observed pasteboard `changeCount`. It calls injected dependencies for content, source app, exclusion decisions, and persistence through `ClipService`.

## Polling Behavior

The first poll establishes a baseline and does not record the current system pasteboard. Later polls compare the current `changeCount` to the stored value:

1. Same count returns `.unchanged`.
2. New count with no text returns `.noText`.
3. New count from an excluded app returns `.excludedApp(SourceApplication?)`.
4. New count with accepted text records through `ClipService.record(...)` and returns `.recorded(ClipItem)`.
5. New count with processor rejection returns `.skipped(ClipSkipReason)`.

The monitor updates its stored `changeCount` whenever the pasteboard count advances, even when the content is skipped, so the same skipped clipboard entry is not retried indefinitely.

## Exclusion Defaults

The static exclusion checker includes PRD default categories:

- 1Password
- Bitwarden
- KeePassXC
- Apple Passwords
- Keychain Access
- loginwindow-related system process

This slice exposes a static checker with default bundle ids and app names. Settings-backed user customization remains deferred to the Settings/Exclusion slice.

## Error Handling

`poll(now:)` is throwing because `ClipService.record(...)` can throw when storage fails. The monitor does not log or expose full clipboard content in errors or progress reports. Tests use sanitized text samples only.

## Testing

Required coverage:

- First poll establishes baseline without recording stale pasteboard text.
- Advancing `changeCount` records text through `ClipService`.
- Unchanged `changeCount` does not record duplicates.
- Excluded source apps do not enter history.
- Sensitive-content skips from `ClipProcessor` are surfaced and not persisted.
- Recorded clips preserve source app name and bundle id.
- Default exclusion checker blocks representative PRD default apps.

## Validation

Targeted validation:

```bash
swift test --filter ClipboardMonitorTests
```

Full validation:

```bash
swift test
swift build
```

