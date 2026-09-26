# AppShell Timer Design

## Scope

This slice adds the first macOS app entry point for ForgeClip. It creates a SwiftPM-buildable SwiftUI menu bar executable that starts the existing `ClipboardMonitor` at launch and polls the system pasteboard every second through an AppKit/Foundation timer.

This is not the full v0.1 UI. It deliberately excludes global hotkeys, floating history panel, settings persistence, paste simulation, launch-at-login, `.app` packaging, signing, and notarization. Those pieces can build on this app shell once the monitoring loop is proven.

## Chosen Approach

Use a SwiftPM executable target instead of creating an Xcode project now.

Alternatives considered:

- Full Xcode `.app` project now: closer to final packaging, but adds scheme/project churn before the runtime loop is stable.
- CLI-only daemon target: easier to test, but does not prove the SwiftUI menu bar lifecycle required by the PRD.
- SwiftPM SwiftUI executable: keeps `swift build` and `swift test` as the primary validation path while proving `MenuBarExtra` and background polling. This is the selected approach.

## Architecture

Add two targets:

- `ForgeClipAppSupport`: a small testable library for app runtime behavior that is not UI-specific.
- `ForgeClipApp`: a thin SwiftUI executable target with `@main`, `MenuBarExtra`, and menu actions.

`ForgeClipAppSupport` owns the reusable app runtime pieces:

- `ClipboardPollingRunner`: starts/stops a repeating timer, calls `ClipboardMonitor.poll(now:)`, and exposes a sanitized status snapshot.
- `ClipboardPollingScheduling`: protocol boundary for timer scheduling.
- `FoundationPollingScheduler`: production scheduler backed by `Timer.scheduledTimer`.
- `ForgeClipAppBootstrap`: creates SQLite storage, `ClipService`, `SystemPasteboardReader`, `WorkspaceSourceApplicationProvider`, `StaticAppExclusionChecker`, `ClipboardMonitor`, and `ClipboardPollingRunner`.

`ForgeClipApp` owns only lifecycle and presentation:

- `ForgeClipApp.swift`: app entry point.
- `ForgeClipAppModel.swift`: starts the runner at launch and surfaces startup errors.
- `MenuBarContentView.swift`: shows monitoring status, start/stop controls, database path, and quit.

## Data Flow

At launch, the app opens the same SQLite path used by the CLI. `FORGECLIP_DATABASE_PATH` remains supported for local testing; otherwise the default Application Support database path is used.

The app model starts `ClipboardPollingRunner` with a 1 second interval. Each timer fire calls the existing `ClipboardMonitor`. The monitor reads `NSPasteboard.general.changeCount`, skips the first baseline poll, checks the foreground app against the static exclusion rules, and records accepted text through `ClipService`.

The menu bar UI reads only sanitized runner status: running state, poll count, recorded count, skipped count, last result kind, and startup error text. It does not print clipboard contents.

## Error Handling

Database open or migration failure prevents monitoring from starting and shows a concise menu error. Polling errors are captured as sanitized error messages in status and do not crash the menu bar app. The runner never exposes full clipboard content through status.

## Testing

Core behavior remains covered by `ClipboardMonitorTests`. This slice adds `ForgeClipAppSupportTests` with fake monitor/pasteboard/scheduler setup to verify:

- starting schedules exactly one repeating timer at 1 second by default;
- duplicate starts do not create duplicate timers;
- timer fires call the monitor and update status;
- recorded/skipped/no-text/excluded results update sanitized counters;
- stopping invalidates the timer.

The SwiftUI executable is validated by `swift build`; interactive menu behavior is kept minimal until the UI panel slice.

## Validation

Targeted validation:

```bash
swift test --filter ClipboardPollingRunnerTests
```

Full validation:

```bash
swift test
swift build
```

Manual smoke command after implementation:

```bash
.build/debug/ForgeClipApp
```

The manual smoke run should show the ForgeClip menu bar item while the process is running from the terminal.

