# Local App Bundle Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a local unsigned `.app` bundle builder for ForgeClipApp.

**Architecture:** Keep SwiftPM as the canonical build system and add a packaging script that wraps the built executable into a macOS app bundle. Bundle metadata lives in a plist template under `Packaging/`, while tests validate generated structure and plist values through shell execution.

**Tech Stack:** SwiftPM, POSIX shell, macOS `plutil`, `/usr/libexec/PlistBuddy`, Swift Testing.

---

### Task 1: Packaging Fixture Tests

**Files:**
- Create: `Tests/ForgeClipCoreTests/AppBundlePackagingTests.swift`
- Create: `Packaging/ForgeClipAppInfo.plist`
- Create: `scripts/build-app-bundle.sh`

- [ ] **Step 1: Write failing tests for bundle generation**

Create `Tests/ForgeClipCoreTests/AppBundlePackagingTests.swift` with tests that run `scripts/build-app-bundle.sh` into a temporary output directory, then assert:

```swift
let appPath = outputDirectory.appending(path: "ForgeClip.app")
#expect(fileManager.fileExists(atPath: appPath.appending(path: "Contents/MacOS/ForgeClipApp").path))
#expect(fileManager.fileExists(atPath: appPath.appending(path: "Contents/Info.plist").path))
#expect(fileManager.fileExists(atPath: appPath.appending(path: "Contents/PkgInfo").path))
```

Also read `Info.plist` through `PropertyListSerialization` and assert:

```swift
#expect(plist["CFBundleExecutable"] as? String == "ForgeClipApp")
#expect(plist["CFBundleName"] as? String == "ForgeClip")
#expect(plist["CFBundleIdentifier"] as? String == "dev.forgeclip.ForgeClip")
#expect(plist["LSUIElement"] as? Bool == true)
```

- [ ] **Step 2: Run tests and verify RED**

Run:

```bash
swift test --filter AppBundlePackagingTests
```

Expected: fail because `AppBundlePackagingTests.swift`, `Packaging/ForgeClipAppInfo.plist`, and `scripts/build-app-bundle.sh` do not exist yet.

### Task 2: Bundle Template And Script

**Files:**
- Create: `Packaging/ForgeClipAppInfo.plist`
- Create: `scripts/build-app-bundle.sh`
- Modify: `Tests/ForgeClipCoreTests/AppBundlePackagingTests.swift`

- [ ] **Step 1: Add `Packaging/ForgeClipAppInfo.plist`**

The template must contain `CFBundleExecutable`, `CFBundleIdentifier`, `CFBundleName`, `CFBundlePackageType`, `CFBundleShortVersionString`, `CFBundleVersion`, `LSMinimumSystemVersion`, `LSUIElement`, and `NSPrincipalClass`.

- [ ] **Step 2: Add `scripts/build-app-bundle.sh`**

The script must:

```sh
#!/usr/bin/env bash
set -euo pipefail
```

Then resolve repo root, configuration, output directory, app name, bundle id, version, build `ForgeClipApp`, find the SwiftPM binary path through `swift build --show-bin-path`, create `Contents/MacOS` and `Contents/Resources`, copy the executable, copy `*.bundle` resource bundles, copy the plist template, patch plist values with `/usr/libexec/PlistBuddy`, and write `APPL????` to `Contents/PkgInfo`.

- [ ] **Step 3: Run focused packaging tests**

Run:

```bash
swift test --filter AppBundlePackagingTests
```

Expected: pass.

### Task 3: Documentation And Validation

**Files:**
- Modify: `README.md` if present, otherwise create `README.md`

- [ ] **Step 1: Document local bundle build**

Add a short "Local App Bundle" section with:

```bash
scripts/build-app-bundle.sh
open .build/app/ForgeClip.app
```

Also document override examples:

```bash
CONFIGURATION=release scripts/build-app-bundle.sh
OUTPUT_DIR=.local/package-test scripts/build-app-bundle.sh
```

- [ ] **Step 2: Run full validation**

Run:

```bash
swift test
swift build --product ForgeClipApp
swift build --product forgeclip
scripts/build-app-bundle.sh
plutil -p .build/app/ForgeClip.app/Contents/Info.plist
```

Expected: tests pass, builds pass, bundle exists, and plist shows `LSUIElement => true`.

- [ ] **Step 3: Manual E2E**

Launch:

```bash
FORGECLIP_DATABASE_PATH="$PWD/.local/e2e-bundle/forgeclip.sqlite" "$PWD/.build/app/ForgeClip.app/Contents/MacOS/ForgeClipApp"
```

Validate safe clipboard capture and `⌘⇧V` open/close behavior with `System Events`, using only sanitized samples.
