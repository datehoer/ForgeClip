# CLI Raw Output Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add exact `forgeclip get <id> --raw` output for scripts and local Agent workflows.

**Architecture:** Extend the existing `ForgeClipCLI` option parser with a `raw` flag, validate command-specific combinations before reading output, and add a raw item output path that returns stored content unchanged.

**Tech Stack:** Swift 6.1, Swift Testing, existing `ForgeClipCore` CLI service.

---

### Task 1: Add Raw CLI Tests

**Files:**
- Modify: `Tests/ForgeClipCoreTests/ForgeClipCLITests.swift`

- [ ] **Step 1: Add failing tests**

Add tests for exact raw output, trailing newline preservation, JSON conflict, and non-get rejection.

- [ ] **Step 2: Run focused tests**

Run:

```bash
swift test --filter ForgeClipCLITests
```

Expected: fail because `--raw` is parsed as a positional argument and exact raw behavior does not exist.

### Task 2: Implement Raw Output

**Files:**
- Modify: `Sources/ForgeClipCore/ForgeClipCLI.swift`

- [ ] **Step 1: Add `raw` to `CLIOptions` and parse `--raw`**

Add `var raw = false` and parse `--raw`.

- [ ] **Step 2: Validate raw command scope**

Reject `--raw` outside `get`, and reject `--raw` combined with `--json`.

- [ ] **Step 3: Add exact raw output for `get`**

For `get`, return `item.content` exactly when `options.raw` is true.

- [ ] **Step 4: Update usage text**

Show `forgeclip get <id> [--json] [--raw]`.

- [ ] **Step 5: Run focused tests**

Run:

```bash
swift test --filter ForgeClipCLITests
```

Expected: CLI tests pass.

### Task 3: Final Validation And Merge

**Files:**
- Validate CLI and full package.

- [ ] **Step 1: Run full tests**

Run:

```bash
swift test
```

Expected: all tests pass.

- [ ] **Step 2: Build CLI and App products**

Run:

```bash
swift build --product forgeclip
swift build --product ForgeClipApp
```

Expected: both products build.

- [ ] **Step 3: Merge and clean worktree**

Merge `cli-raw-output` into `main`, rerun tests/build on `main`, remove the worktree, and delete the branch.

---

## Self-Review

- Spec coverage: exact raw output, newline preservation, JSON conflict, non-get rejection, usage update, tests.
- Incomplete-marker scan: passed.
- Type consistency: `CLIOptions.raw` and `--raw` are used consistently.
