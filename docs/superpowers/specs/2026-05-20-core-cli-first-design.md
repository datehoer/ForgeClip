# Core CLI First Design

## Scope

The first development slice builds the non-UI foundation for ForgeClip v0.1. It creates a Swift Package with a reusable core library and a `forgeclip` executable. The slice covers clip modeling, content processing, sensitive-content skipping, simple type detection, deterministic in-memory storage for tests, and CLI commands that can emit JSON.

This slice deliberately excludes the macOS menu bar app, global hotkey, paste simulation, SQLite/GRDB persistence, AI, images, rich text, LAN sync, and HTTP/Unix socket APIs. Those features depend on the core contracts created here.

## Architecture

The package will contain three targets:

- `ForgeClipCore`: shared library for models, processing, storage protocol, and CLI service logic.
- `forgeclip`: executable target that parses command-line arguments and calls `ForgeClipCore`.
- `ForgeClipCoreTests`: Swift Testing coverage for behavior that must stay stable across app and CLI.

Core files stay small and focused:

- `ClipItem.swift`: value model and content type enum.
- `ClipProcessor.swift`: hash, type detection, max-length decision, and sensitive-content skip decision.
- `ClipStore.swift`: storage protocol and deterministic in-memory implementation for this slice.
- `ClipService.swift`: recent/get/search/pin/unpin orchestration over a store.
- `ForgeClipCLI.swift`: command parser and JSON/text output for the executable.

## Data Flow

Tests and future app code submit raw copied text plus optional source-app metadata to `ClipProcessor`. The processor returns either a skip decision or a normalized `ClipItem` draft. `ClipService.record` persists new items or updates an existing item with the same content hash. CLI commands query the service and format results.

For this slice, CLI persistence is intentionally not claimed as complete because the PRD's durable store is SQLite/GRDB and belongs in the next storage slice. The CLI will support a local JSON seed file flag for manual smoke testing and deterministic output, but the storage contract remains ready for SQLite.

## Error Handling

Invalid commands return a non-zero exit code and concise usage text. Missing clip ids return a non-zero exit code without printing sensitive content. Sensitive-content matches are skipped by the processor and represented in tests with redacted sample strings only.

## Testing

The first slice uses Swift Testing and `swift test`.

Required coverage:

- Same content produces one logical clip and increments `copyCount`.
- Sensitive keyword samples are skipped.
- JSON, URL, shell/log/code/text type detection follows PRD priority.
- Search is case-insensitive over content, type, and source app.
- Pin/unpin changes item state and pinned items sort before non-pinned items.
- CLI JSON output is valid and includes the fields expected by the PRD.

## Validation

Primary validation command:

```bash
swift test
```

Build validation:

```bash
swift build
```

Manual CLI smoke checks after implementation:

```bash
.build/debug/forgeclip recent --limit 5 --json
.build/debug/forgeclip search error --limit 5 --json
```

The next implementation slice should replace the in-memory/manual seed path with SQLite/GRDB persistence before claiming v0.1 CLI persistence.
