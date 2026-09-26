# CLI Raw Output Design

## Scope

Add `forgeclip get <id> --raw` for v0.1 CLI usage. This is a CLI-only slice and does not change App, clipboard monitoring, storage schema, search ranking, or paste behavior.

## Behavior

- `forgeclip get <id> --raw` writes the exact stored clip content to stdout.
- Raw output does not append an extra newline. If the stored content has a trailing newline, that newline is preserved because it is part of the content.
- `--raw` is only valid with `get`.
- `--raw` cannot be combined with `--json`; the command returns a non-zero exit code with a sanitized error.
- Missing clips still return non-zero without printing clipboard content.

## Rationale

The current non-JSON `get` command prints the full content plus an added newline, which is convenient for humans but not exact enough for local scripts and Agent workflows. The PRD command draft includes `forgeclip get clip_abc123 --raw`, so this slice gives scripts a byte-preserving path without changing the existing human-readable default.

## Testing

Add `ForgeClipCLITests` coverage for:

- Raw get returns exact content without an added newline.
- Raw get preserves an existing trailing newline.
- `--raw --json` is rejected without printing content.
- `recent --raw` is rejected because raw output only applies to `get`.
