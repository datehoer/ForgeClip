# PopUpButton

macOS 弹出式按钮（NSPopUpButton），用于从 3 个以上互斥选项中选一个：界面语言、AI 模型。

**Props**：`options`（字符串或 `{value,label}`）、`value` + `onChange(value)` 或 `defaultValue`、`label`（无障碍名称）、`size`（`md` / `sm`）。

- 2–3 个选项且需要同时看到时用 `SegmentedControl`。
- 语言选项固定为：跟随系统 / System Default、简体中文、English；语言名称用其自身语言书写。
