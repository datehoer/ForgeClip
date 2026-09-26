# Image Clipboard History Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Record image clipboard entries locally, preview them in History, and paste them back to the system pasteboard.

**Architecture:** Extend core clip metadata with `image`, store image bytes on disk through a file-backed image asset store, and keep SQLite responsible for metadata only. The monitor records text first, then image-only clipboard payloads; paste service writes text or image based on clip type.

**Tech Stack:** Swift 6.1, AppKit `NSPasteboard`/`NSImage`, GRDB SQLite, SwiftUI.

---

### Task 1: Core Image Metadata And Asset Storage

**Files:**
- Modify: `Sources/ForgeClipCore/ClipItem.swift`
- Create: `Sources/ForgeClipCore/ImageClipMetadata.swift`
- Create: `Sources/ForgeClipCore/ClipImageStore.swift`
- Modify: `Sources/ForgeClipCore/ForgeClipDatabase.swift`
- Test: `Tests/ForgeClipCoreTests/ImageClipMetadataTests.swift`
- Test: `Tests/ForgeClipCoreTests/ClipImageStoreTests.swift`

- [x] Add `.image` to `ClipContentType`.
- [x] Add `ClipboardImageContent`, `ImageClipMetadata`, and JSON encode/decode helpers.
- [x] Add `FileClipImageStore` that stores bytes under `Assets/Images/<hash>.<ext>`.
- [x] Add tests for metadata round-trip and file storage/read/delete.
- [x] Commit: `feat: add image clip asset storage`.

### Task 2: Recording Image Clipboard Payloads

**Files:**
- Modify: `Sources/ForgeClipCore/ClipProcessor.swift`
- Modify: `Sources/ForgeClipCore/ClipService.swift`
- Modify: `Sources/ForgeClipCore/ClipboardMonitor.swift`
- Modify: `Sources/ForgeClipCore/SystemClipboardAdapters.swift`
- Modify: `Sources/ForgeClipAppSupport/ForgeClipAppBootstrap.swift`
- Test: `Tests/ForgeClipCoreTests/ClipboardMonitorTests.swift`
- Test: `Tests/ForgeClipCoreTests/ClipServiceTests.swift`

- [x] Extend `PasteboardReading` with `imageContent()`.
- [x] Implement `SystemPasteboardReader.imageContent()` for PNG/TIFF pasteboard data.
- [x] Add `ClipService.record(image:sourceAppName:sourceBundleID:now:)`.
- [x] Update `ClipboardMonitor.poll()` to record images when text is absent.
- [x] Wire `FileClipImageStore` into app bootstrap.
- [x] Add tests for image recording, no-text fallback, and dedupe.
- [x] Commit: `feat: record image clipboard entries`.

### Task 3: Paste Images Back

**Files:**
- Modify: `Sources/ForgeClipCore/PasteService.swift`
- Modify: `Sources/ForgeClipCore/SystemPasteAdapters.swift`
- Test: `Tests/ForgeClipCoreTests/PasteServiceTests.swift`

- [x] Extend `PasteboardWriting` with `writeImage(_:pasteboardType:)`.
- [x] Update `PasteService.paste()` to write image bytes for `.image` clips.
- [x] Implement `SystemPasteboardWriter.writeImage`.
- [x] Add a test for image paste metadata updates.
- [ ] Add a regression test for missing image asset data returning `PasteServiceError.imageDataUnavailable`.
- [x] Commit: `feat: paste image clips`.

### Task 4: Image UI Presentation

**Files:**
- Modify: `Sources/ForgeClipAppSupport/HistoryMenuModel.swift`
- Modify: `Sources/ForgeClipApp/ForgeClipStyle.swift`
- Modify: `Sources/ForgeClipApp/HistoryPanelController.swift`
- Modify: `Sources/ForgeClipApp/MenuBarContentView.swift`
- Test: `Tests/ForgeClipCoreTests/HistoryMenuModelTests.swift`

- [x] Expose `metadataJSON` on `HistoryMenuItem`.
- [x] Add image visual style and Images filter.
- [x] Show local image preview in History detail pane when asset exists.
- [x] Disable Paste Plain for image entries.
- [x] Add tests for image presentation labels.
- [x] Commit: `feat: show image clips in history`.

### Task 5: Verification

**Files:**
- No source changes unless verification exposes a defect.

- [x] Run `swift test`.
- [x] Run `swift build --product ForgeClipApp`.
- [x] Run `swift build --product forgeclip`.
- [x] Run `scripts/build-app-bundle.sh`.
- [x] Smoke test image copy with a safe generated local image and temporary database.
- [x] Commit any smoke-driven fixes. No smoke-driven source fixes were needed.

---

## Execution Record

### What Shipped

- Commit `92e0216 docs: plan image clipboard history`: captured the image clipboard history design and implementation plan.
- Commit `ec01659 feat: add image clip asset storage`: added `.image`, image metadata JSON, file-backed asset storage, and asset-directory routing beside SQLite.
- Commit `b3efdaf feat: record image clipboard entries`: added AppKit pasteboard image reading, image-only monitor fallback, image recording, SHA-256 image dedupe, and app bootstrap wiring.
- Commit `77a2525 feat: paste image clips`: added image write-back through `PasteService` and `SystemPasteboardWriter`.
- Commit `9417832 feat: show image clips in history`: exposed metadata to UI, added Images filter, thumbnails, detail preview, and disabled plain-text paste for image clips.

### Implementation Flow

1. Confirmed this is an explicit scope expansion beyond the original v0.1 text-only guardrail.
2. Wrote a design spec first: `docs/superpowers/specs/2026-05-21-image-clipboard-history-design.md`.
3. Broke the work into small commits: storage, recording, paste-back, UI, then verification.
4. Used TDD for the core behavior:
   - `ImageClipMetadataTests.imageMetadataRoundTripsThroughJSON`
   - `ClipImageStoreTests.fileImageStoreWritesReadsAndDeletesImageData`
   - `ClipServiceTests.recordingImageStoresMetadataAndDeduplicatesByImageBytes`
   - `ClipboardMonitorTests.imageOnlyChangeRecordsImageWhenNoTextIsAvailable`
   - `PasteServiceTests.imagePasteWritesImageDataAndUpdatesMetadata`
   - `HistoryMenuModelTests.historyItemsExposeImageMetadataForUIPreview`
5. Kept image bytes local under `Assets/Images/` and stored only metadata in SQLite.
6. Preserved text precedence: if text exists on the pasteboard, the monitor records text instead of also recording image payloads.
7. Ran a temporary-database smoke test with a generated PNG so default user history was not polluted.
8. Closed the temporary app instance and reopened `.build/app/ForgeClip.app` normally.

### Verification Evidence

- Full tests: `swift test` passed with 87 tests.
- App build: `swift build --product ForgeClipApp` passed.
- CLI build: `swift build --product forgeclip` passed.
- Bundle build: `scripts/build-app-bundle.sh` built `.build/app/ForgeClip.app`.
- Smoke database: `.local/image-history-safe/run-ui/forgeclip.sqlite`.
- Smoke asset directory: `.local/image-history-safe/run-ui/Assets/Images/`.
- Smoke screenshot: `.local/image-history-safe/run-ui/history-panel.png`.
- CLI smoke command confirmed an `image` row:
  `FORGECLIP_DATABASE_PATH=.local/image-history-safe/run-ui/forgeclip.sqlite .build/debug/forgeclip recent --json --limit 3`

## Next Plan

### P0: Close Test Coverage Gap

- [ ] Add a focused regression test for image clips whose metadata exists but asset bytes are missing.
- [ ] Expected behavior: `PasteService.paste()` throws `PasteServiceError.imageDataUnavailable` and does not call the paste trigger.
- [ ] Run `swift test --filter PasteServiceTests`.
- [ ] Commit: `test: cover missing image paste data`.

### P1: Image Lifecycle Hardening

- [ ] Add a cleanup test that `clear(includePinned: true)` removes image assets for pinned and unpinned image clips.
- [ ] Add a cleanup test that overflow cleanup removes assets for deleted image clips.
- [ ] Review whether failed DB saves after asset writes can leave orphan files; if yes, add best-effort rollback or a maintenance cleanup command.
- [ ] Run `swift test --filter ClipServiceTests`.

### P1: CLI And Agent-Friendly Image Output

- [ ] Decide whether `forgeclip recent --json` should include parsed image metadata fields in addition to raw `metadata_json`.
- [ ] If added, keep output secret-safe and path-local; do not dump binary image data.
- [ ] Add JSON contract tests before changing CLI output.

### P2: UI Polish

- [ ] Add image thumbnails to the compact menu-bar history list if the layout remains stable.
- [ ] Add a clearer fallback state when an image asset is missing.
- [ ] Check the Images filter with multiple mixed clip types and a longer history list.
- [ ] Capture updated screenshots under `.local/` after UI changes.

### P2: User Settings

- [ ] Consider a user setting for max image byte size.
- [ ] Consider a user setting for enabling/disabling image history separately from text history.
- [ ] Keep default behavior local-first and avoid cloud processing.
