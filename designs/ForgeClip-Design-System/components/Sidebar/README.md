# Sidebar

历史面板左侧筛选栏：全部、置顶、代码、链接、图片、文本、富文本；底部“设置…”打开设置窗口，“帮助”打开帮助页。

**Props**：`selected`、`counts`（`{id: 数量}`，统计全部历史）、`onSelect(id)`（包括 `settings`、`help`）、`items`、`heading`、`footer`。

- 当前项 `accent-soft` 底色，图标和计数 `accent-text`，文字加粗。
- 宽度固定 `sidebar-width`；英文标签过长时省略，不换行。
