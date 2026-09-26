# SQLite Persistence Design

## Scope

This slice replaces the CLI's process-local in-memory store with a durable SQLite-backed store built with GRDB. It keeps the current Core/CLI boundary: no SwiftUI app, no clipboard monitor, no paste simulation, no AI, and no HTTP/Unix socket server.

The goal is for the future menu bar app and the current CLI to share the same `ClipStore` contract and database schema. The CLI can read and mutate persisted clips through `recent`, `get`, `search`, `pin`, and `unpin`. Clip creation still normally belongs to the future app/clipboard monitor, but tests can seed the database through `ClipService.record`.

## Architecture

Add GRDB as a Swift Package dependency for `ForgeClipCore`.

New storage units:

- `ForgeClipDatabase`: owns default database path, directory creation, and migrations.
- `SQLiteClipStore`: conforms to `ClipStore` using a GRDB `DatabaseQueue`.

Existing units remain stable:

- `ClipService` keeps orchestration and sorting behavior.
- `ForgeClipCLI` remains service-injected and does not know whether storage is in memory or SQLite.
- `main.swift` opens the SQLite store and injects it into `ForgeClipCLI`.

## Database

The first migration creates a `clips` table with columns matching the current `ClipItem` model and PRD v0.1 needs:

- `id` text primary key
- `content`, `content_hash`, `content_type`
- `source_app`, `source_bundle_id`
- `created_at`, `updated_at`, `last_copied_at`, `last_pasted_at`
- `copy_count`, `paste_count`
- `is_pinned`, `is_favorite`
- `tags_json`, `ai_summary`, `metadata_json`

Indexes:

- Unique index on `content_hash` for dedup lookup.
- Index on `last_copied_at` for recent ordering.
- Index on `is_pinned` for future cleanup and sort behavior.

Dates are stored as Unix epoch seconds for predictable tests and simple SQL ordering. Tags are stored as JSON text for now.

## CLI Runtime Path

`main.swift` uses `FORGECLIP_DATABASE_PATH` when present. Otherwise it creates the default database under the user Application Support directory:

```text
~/Library/Application Support/ForgeClip/forgeclip.sqlite
```

This keeps smoke tests and future automation able to point the CLI at a disposable database without changing product defaults.

## Error Handling

Database open or migration errors print a concise message to stderr and exit non-zero. CLI command errors continue to avoid printing clipboard content. SQLite tests use temporary directories and remove them after the test process exits naturally.

## Testing

Required tests:

- Migration creates a usable empty database.
- Saving and reopening a clip preserves all fields needed by v0.1.
- Lookup by id and `contentHash` works.
- `ClipService` deduplicates across SQLite store instances.
- Pin/unpin persists after reopening.
- CLI can read from a SQLite-backed service with the same JSON output contract.

## Validation

Primary verification:

```bash
swift test
swift build
```

Smoke verification with a disposable empty database:

```bash
FORGECLIP_DATABASE_PATH=.local/smoke/forgeclip.sqlite .build/debug/forgeclip recent --limit 5 --json
```

Expected output is `[]` unless the database has been seeded by tests or a future app build.
