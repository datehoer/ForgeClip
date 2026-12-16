# HistoryPanel

浮动历史面板（默认 `⌘⇧V`）：侧边栏筛选、搜索框、记录列表、详细预览、底部快捷键提示。组合示例页，预览中可切换中英文、点击筛选和记录。

**Props**：`clips`、`filter`、`counts`、`query`、`selectedIndex`、`hasMore`。

- 尺寸 `panel-width` × `panel-height`，圆角 `radius-lg`，投影 `shadow-panel`。
- 三栏：`sidebar-width` 侧边栏 / 弹性列表 / 280px 预览。筛选无结果时显示 `EmptyState`。
- 右键记录打开 `ContextMenu`；选择记录后是否自动粘贴由“选择后自动粘贴”设置决定。
