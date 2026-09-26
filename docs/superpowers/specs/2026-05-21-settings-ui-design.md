# Settings UI Design

## Scope

This slice adds the first v0.1 settings window for ForgeClip. It lets users edit the settings core that already exists: maximum history count, maximum content length, sensitive-content recording policy, paste-after-selection, source app display, and excluded app bundle ids.

This slice deliberately excludes global hotkey registration, launch-at-login implementation, Accessibility permission onboarding, packaging, sync, AI settings, and any HTTP/Unix socket agent API.

## Architecture

`ForgeClipAppSupport` gets a testable `SettingsEditorModel` that adapts `SettingsService` for SwiftUI. The model owns editable form fields, validates numeric values, normalizes excluded bundle ids, and persists changes through `SettingsService.update`.

`ForgeClipAppBootstrap.makeAppServices` creates the editor model alongside the existing history model and settings service. `ForgeClipAppModel` publishes it to the app.

`ForgeClipApp` adds a standard macOS `Settings` scene. `MenuBarContentView` adds a gear icon button in the monitoring footer that opens that scene through SwiftUI's `openSettings` action. `SettingsView` lives in the app target and renders compact macOS controls over the editor model.

## Behavior

- The settings window shows two tabs: General and Privacy.
- General includes maximum history count, maximum content length, paste-after-selection, show source app, and the default hotkey string as a read-only v0.1 placeholder.
- Privacy includes sensitive detection toggles and a bundle-id exclusion list.
- Adding a bundle id trims whitespace, lowercases for canonical matching, and ignores duplicates.
- Removing a bundle id updates the draft immediately; saving persists it.
- Invalid numeric fields do not persist and show sanitized validation errors.
- Settings save/reload never prints clipboard content.

## Testing

Unit coverage targets the editor model, not SwiftUI rendering:

- Saving valid fields persists to JSON settings.
- Invalid numeric values are rejected and do not overwrite stored values.
- Excluded bundle ids are normalized, deduplicated, removable, and persisted.

Validation:

```bash
swift test --filter SettingsEditorModelTests
swift test
swift build --product ForgeClipApp
```
