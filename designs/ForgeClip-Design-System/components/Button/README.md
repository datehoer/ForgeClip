# Button

macOS 风格按钮，四种变体：`default`、`primary`（`accent` 填充）、`destructive`（`danger` 填充）、`plain`（无边框工具按钮）。

**Props**：`variant`、`size`（`md` 28px / `sm` 22px）、`icon`（内置图标名）、`disabled`、`onClick`、`title`、`children`。

- 每个视图最多一个 `primary`：历史详情是“粘贴 / Paste”，对话框是确认动作。
- `destructive` 只用于不可撤销的操作（清空全部、删除），并且必须经过 `ConfirmDialog`。
- 仅图标按钮（不传 `children`）必须传 `title`，它同时是悬停提示和无障碍名称。
- 按钮宽度随文字，不要写死：英文通常比中文长 1.5–2.5 倍（“粘贴” → “Paste as Plain Text”）。
- 打开新窗口或需要进一步输入的按钮加省略号：“清空全部…”“Clear All…”“导出…”。
