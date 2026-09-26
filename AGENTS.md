# ForgeClip Agent Guide

These instructions apply to the whole ForgeClip repository.

## Project Scope

- ForgeClip is a macOS native clipboard context center for developers and local agent workflows.
- The current product source of truth is `forge_clip_完整_prd_v_0.md`. Keep implementation aligned with the v0.1 MVP unless the user explicitly changes scope.
- v0.1 is the text-only core loop: copy -> record -> search -> select -> paste -> CLI access.
- Do not add AI, image history, rich text history, LAN sync, plugin systems, cloud sync, or HTTP/Unix socket agent APIs to v0.1 unless explicitly requested.
- Prefer local-first behavior. Do not upload clipboard content or call cloud services by default.

## Architecture Routing

- Follow the PRD module boundaries when code is scaffolded:
  - `AppShell`: menu bar, app lifecycle, settings entry.
  - `ClipboardMonitor`: `NSPasteboard` polling with `changeCount`.
  - `ClipProcessor`: deduplication, type detection, content length checks, sensitive content detection.
  - `Storage`: SQLite/GRDB models, repositories, migrations.
  - `SearchService`: history search and ranking.
  - `PasteService`: write selected content back to the pasteboard and trigger paste behavior.
  - `SettingsService` and `ExclusionService`: user preferences and excluded app rules.
  - `CLI`: `recent`, `get`, `search`, `pin`, `unpin`, and cleanup commands.
- Keep app and CLI storage contracts shared. Do not let the CLI invent a separate schema or read path.
- Treat type detection as a UI/search hint in v0.1, not as a hard business-logic dependency.

## Product Guardrails

- Default history limit is 1000 items unless settings override it.
- Pin items must survive automatic cleanup.
- Deduplication is by content hash: repeated copies update timestamps/counts and move the item to the recent position.
- Default excluded apps include password managers and Keychain-related apps from the PRD.
- Sensitive content detection should default to skip mode for token/password/private-key-like content.
- Never print or persist full secret-bearing clipboard contents in logs, progress reports, tests, fixtures, or CLI examples.
- AI features are post-v0.1 and local-first. Cloud model calls require explicit user opt-in.

## Commands And Validation

- Before running a build or test command, verify the project surface that defines it (`Package.swift`, `.xcodeproj`, `.xcworkspace`, or maintained scripts). Do not report an unverified command as canonical.
- Once a Swift Package exists, prefer targeted checks first, then wider checks:
  - Dependency resolution: `swift package resolve`
  - Build: `swift build`
  - Tests: `swift test`
- If an Xcode project is introduced, verify the actual scheme before using `xcodebuild`.
- Validate behavior against PRD acceptance criteria, especially:
  - Clipboard text appears in history within 1 second.
  - Repeated identical copies create one row and increment counts.
  - App restart preserves history and settings.
  - Search stays responsive for 1000 records.
  - Pin items are not removed by cleanup.
  - Excluded apps and sensitive-content matches do not enter history.
  - CLI `recent`, `get`, and `search` can emit JSON that scripts can parse.

## Progress Reporting

When running commands, reading or writing files, testing UI flows, checking logs, or validating clipboard behavior, prefer concise Chinese progress blocks for meaningful steps. Do not use the full block for every trivial command if it would add noise.

Adapt the block to ForgeClip: name the source under investigation, the affected layer, and the validation target.

- Source examples: sanitized copied text category, source app bundle id, CLI command, database fixture, settings entry, or PRD section.
- Layer examples: SwiftUI App, Menu Bar, ClipboardMonitor, ClipProcessor, Storage/SQLite, SearchService, PasteService, Settings/Exclusion, CLI, Agent interface, AI/local model, Packaging.
- Evidence examples: file paths, test commands, sanitized clip samples, bundle ids, local database paths, render or UI screenshots under `.local/`, local logs under `.local/`, or exact local artifacts.
- Do not include secret-bearing output. Redact tokens, private keys, passwords, internal URLs, and clipboard contents that look sensitive.

Use this format:

```md
> 🧩 步骤：{一句话描述正在做什么}
> 🎯 目的：{为什么要做}
> ▶️ 执行：{命令、页面、文件路径或操作}
> ✅ 结果：{当前状态}
> 🧾 证据：{可验证证据路径}
> 📝 备注：{可选；最多一句}
```

## Codex Automations

- For project-scoped automations, the Codex app must be running and the project must be available on disk.
- Test automation prompts manually in a normal thread before scheduling them.
- Make automation prompts durable: state the scope, what to inspect each run, how to decide whether there are findings, what validation to run, and when to ask the user for input.
- If this directory is not a Git repository, keep automations read-only or explicitly scoped because runs operate directly in the project directory.
- After a Git repository exists, prefer dedicated worktrees for automations that may edit files. Use local-project mode only for read-only checks or when the user explicitly wants the main checkout modified.
- Automations inherit sandbox and approval settings. Treat unattended full-access runs as high risk, especially around clipboard data, local databases, credentials, and cleanup commands.
- Use skills explicitly in automation prompts when a repeatable workflow owns the task, for example `$agents-md-improver` for future AGENTS.md maintenance.

## Repository Instruction Maintenance

- Keep `AGENTS.md` focused on durable execution rules, commands, safety boundaries, and validation expectations.
- Put human onboarding in `README.md`, architecture rationale in `ARCHITECTURE.md`, and temporary task state in task-tracking docs.
- Add a new rule only when it is stable, concrete, non-obvious, and likely to prevent repeated search or mistakes.
- If a future rule applies only to one subtree, create a local `AGENTS.md` in that subtree instead of expanding this root file.
