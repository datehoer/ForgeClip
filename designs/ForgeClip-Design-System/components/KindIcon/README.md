# KindIcon

记录类型图标：28px 方块内一个 16px 线性图标，颜色取 `kind-*` 令牌。

**Props**：`kind` — `text` `rich` `code` `json` `url` `shell` `log` `prompt` `image`（未知值按 `text`）；`bare` 去掉方块底。

- 颜色不是唯一区分手段：每种类型图标形状不同，且带类型名作为 `aria-label`。
- 图片记录在列表中优先显示缩略图（`ClipRow` 的 `thumbnail`）。
