# ClipRow

一条历史记录：类型图标或缩略图，首行内容预览，次行“来源应用 · 时间”，右侧置顶图钉和重复复制次数。

**Props**：`kind`、`preview`、`source`、`time`、`copies`（>1 显示 `×N`）、`pinned`、`thumbnail`、`selected`、`listFocused`（`false` 为失焦灰）、`showSource`（读取“显示来源应用”设置，`false` 时次行只显示时间）、`onClick`、`onContextMenu`（打开 `ContextMenu`）。

- 选中且列表有焦点：`accent` + `on-accent`；列表失焦：`selection-inactive` + `ink`。
- 置顶记录用 `accent-soft` 底色，并排在结果前面。
- 代码、JSON、Shell、日志预览用等宽 `code`；其他用 `body`。
- 行高固定 `row-clip`（52px）；时间按界面语言格式化（“2 分钟前 / 2 min ago”）。
