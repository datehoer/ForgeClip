# SegmentedControl

分段控件，用于 2–4 个需要同时可见的互斥选项：同步范围、SSH 粘贴格式、预览中的语言切换。

**Props**：`options`（字符串或 `{value,label,icon}`）、`value`、`onChange(value)`、`label`。

- 选中段用 `fill-control` 浮起，底槽是 `fill-track`；不要用强调色填充选中段。
- 设置窗口的页签用 `SettingsToolbar`，不用分段控件。
