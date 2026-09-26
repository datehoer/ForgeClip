# Image Clipboard History Design

## Scope

ForgeClip should record image clipboard entries when the pasteboard contains image data and no text payload. This is an explicit post-v0.1 extension requested by the user; it remains local-first and does not upload images.

## Behavior

- Text clipboard behavior remains unchanged and continues to take precedence when text is present.
- Image-only clipboard changes are stored as image history items.
- Image binary data is saved under the local ForgeClip data directory, adjacent to the configured SQLite database.
- SQLite stores image metadata only: content type, image summary, content hash, relative asset path, pasteboard type, byte count, width, and height.
- Re-copying identical image bytes deduplicates by image data hash, updates timestamps and copy count, and keeps the existing asset file.
- Selecting an image item can write the image data back to the pasteboard and optionally trigger paste.
- History UI shows image entries with an Images filter, image icon, dimensions/size metadata, and a local preview when the asset file is available.
- Clear/delete operations remove history rows. Image file cleanup is best-effort and local; failures should not print or expose image contents.

## Constraints

- No cloud sync, AI, LAN sync, or external image APIs.
- No rich text history.
- No OCR or image analysis.
- No secret-bearing logs or image binary dumps in tests/progress.
- The existing CLI can list image items as metadata summaries; raw image output is not added in this pass.

## Validation

- Unit tests cover image metadata encoding, file-backed image asset storage, monitor recording, deduplication, pasteboard write-back, and UI presentation metadata.
- Existing text tests must keep passing.
- Build both `ForgeClipApp` and `forgeclip`.
- UI smoke uses a generated safe local image in a temporary database.
