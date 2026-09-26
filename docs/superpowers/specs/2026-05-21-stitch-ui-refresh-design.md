# Stitch UI Refresh Design

## Scope

Refresh the existing ForgeClip v0.1 macOS SwiftUI surfaces using the Stitch assets in `docs/stitch_forgeclip_clipboard_manager` as visual reference.

This slice updates:
- Menu bar window content, based on `forgeclip_menubar_menu`.
- Global history panel opened by `Command + Shift + V`, based on `forgeclip_history_panel` and `forgeclip_search_results_refined`.
- Settings window, based on `forgeclip_settings`.

This slice does not add image history, account management, upgrade flows, cloud sync, sharing, editing, auto-tags, rich text, or AI features. Stitch screens that show those concepts are visual references only.

## UX Direction

The UI should feel like a compact native macOS utility: light, quiet, glass-like surfaces, dense rows, clear selection, and low-noise icon actions. Use the Stitch palette direction with Forge Blue as the primary action/selection color and subtle gray surfaces. Prefer system fonts so the app remains native even though the HTML references Inter and JetBrains Mono.

## Menu Bar Window

The menu bar surface remains compact and keeps the same functional controls:
- Header with ForgeClip name, icon, refresh, focus/search affordance, settings, and quit.
- Search field.
- Scrollable recent/search history rows.
- Row metadata: type badge, source app, copy count, paste count, pinned state.
- Row actions: pin/unpin, paste, paste plain.
- Footer with monitoring state, start/stop controls, counters, database path, settings, and quit.

## Global History Panel

The global panel becomes a larger split view:
- Left navigation rail for current v0.1 categories: All Clips, Pinned, Code, Links, Text.
- Top search bar with `Command + F` hint and local type chips.
- Center list of loaded/search-matched clips with stronger selected-row treatment.
- Right detail pane for the selected clip, including full text preview, type/source/count metadata, and paste/paste-plain/pin actions.
- Bottom status bar with loaded item count, database path, and monitoring state.

The existing keyboard behavior must remain:
- `Command + Shift + V` toggles the panel.
- Search focuses on open.
- Up/down moves selection.
- `Return` pastes selected.
- `Command + Return` pastes selected plain.
- `Command + P` toggles pin.
- `Esc` closes the panel.

## Settings Window

Settings keeps the existing General and Privacy capabilities, presented in a row-based macOS settings layout:
- General: maximum history size, maximum content length, global shortcut recorder, paste after selection, show source app.
- Privacy: sensitive detection, record sensitive matches, excluded app bundle IDs with add/remove.
- Save and Reload stay explicit.

No Account tab is implemented in v0.1.

## Validation

Automated validation:
- `swift test`
- `swift build --product ForgeClipApp`
- `swift build --product forgeclip`
- `scripts/build-app-bundle.sh`

Manual/UI validation:
- Launch `.build/app/ForgeClip.app`.
- Copy safe sample text only.
- Open the panel with `Command + Shift + V`.
- Confirm search focus, row selection, detail preview, paste controls, and no panel/search blue focus ring regression.
- Capture sanitized screenshots under `.local/stitch-ui-refresh/`.
