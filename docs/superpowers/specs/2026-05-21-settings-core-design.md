# Settings Core Design

## Scope

This slice adds the v0.1 settings and cleanup core behind the existing app and CLI. It covers durable settings storage, configurable app exclusion, max-history cleanup that preserves pinned clips, and CLI delete/clear commands.

This slice deliberately excludes the visual Settings window, launch-at-login wiring, global hotkey registration, floating panel keyboard navigation, and HTTP/Unix socket APIs. Those features should build on these core services later.

## Architecture

New settings code lives in `ForgeClipCore` so the app, CLI, and future UI share one contract:

- `ForgeClipSettings`: Codable settings model with PRD defaults.
- `SettingsStoring`: load/save protocol.
- `JSONSettingsStore`: local Application Support JSON store.
- `SettingsService`: cached read/update facade.
- `SettingsAppExclusionChecker`: `AppExclusionChecking` implementation backed by settings plus default password-manager exclusions.

`ClipService` gains max-history cleanup and manual deletion methods. Cleanup operates through `ClipStore.delete(id:)`, keeps pinned clips during automatic cleanup, and deletes oldest unpinned clips beyond `maxHistoryCount`.

`ForgeClipAppBootstrap.makeAppServices` loads settings and wires `ClipProcessor`, `SettingsAppExclusionChecker`, and `ClipService(maxHistoryCount:)` from the same settings object. The older `makePollingRunner` remains as a focused test helper.

`forgeclip` CLI gains:

- `delete <id> [--json]`: delete one clip by id.
- `clear [--older-than 30d] [--include-pinned] [--json]`: clear unpinned clips by default; include pinned only when explicit.

## Behavior

- Default `maxHistoryCount` is 1000.
- Default exclusions include 1Password, Bitwarden, KeePassXC, Apple Passwords, Keychain Access, and loginwindow.
- Missing settings file loads defaults and does not create a file until save/update.
- Settings save writes JSON locally, never uploads content.
- Automatic cleanup never removes pinned clips.
- Manual `delete` can remove any clip, including pinned, because it is explicit.
- Manual `clear` protects pinned clips unless `--include-pinned` is passed.
- CLI destructive output reports counts/ids only and never prints clipboard content.

## Testing

Required coverage:

- Settings store loads defaults on missing file and persists saved values.
- Settings-backed exclusion checker blocks default and user-configured bundle ids.
- ClipService max-history cleanup deletes oldest unpinned clips and keeps pinned clips.
- CLI `delete` and `clear` work without printing stored content.
- Bootstrap exposes settings service and uses saved settings path.

Validation:

```bash
swift test --filter Settings
swift test --filter ClipServiceTests
swift test --filter ForgeClipCLITests
swift test --filter ClipboardPollingRunnerTests/bootstrapCreatesAppServicesWithSettingsService
swift test
swift build --product ForgeClipApp
```
