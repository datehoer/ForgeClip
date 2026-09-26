# Local App Bundle Design

## Scope

ForgeClip needs a local macOS `.app` bundle so AppKit menu bar, global hotkey, and Accessibility behavior are tested in the same shape users will run. This slice only builds a local unsigned bundle. It does not add notarization, installer generation, auto-update, release signing, or cloud distribution.

## Approach

Add a small repository-owned packaging layer:

- `Packaging/ForgeClipAppInfo.plist` is the source-controlled app metadata template.
- `scripts/build-app-bundle.sh` runs `swift build --product ForgeClipApp`, creates `ForgeClip.app`, copies the executable, copies SwiftPM resource bundles into `Contents/Resources`, and writes final plist values.
- The default output is `.build/app/ForgeClip.app`; callers can override output directory, configuration, app name, bundle id, and version through environment variables.

The script keeps SwiftPM as the build source of truth. It packages the existing product instead of introducing an Xcode project.

## Bundle Contract

The generated app bundle must contain:

- `Contents/MacOS/ForgeClipApp`
- `Contents/Info.plist`
- `Contents/PkgInfo`
- `Contents/Resources/*.bundle` for SwiftPM dependency resource bundles when present

`Info.plist` must set `LSUIElement=true` so ForgeClip stays a menu bar app without a Dock icon by default.

## Validation

Automated checks should verify the generated bundle structure and plist values without launching the GUI. Manual E2E should then launch `Contents/MacOS/ForgeClipApp` with an isolated `FORGECLIP_DATABASE_PATH` and validate:

- safe clipboard text is recorded into the isolated database,
- `⌘⇧V` opens `ForgeClip History`,
- the search field receives Accessibility focus,
- repeating `⌘⇧V` closes the panel.

## Non-Goals

- No signing identity management.
- No notarization.
- No `.dmg` or `.pkg` installer.
- No app icon work in this slice.
