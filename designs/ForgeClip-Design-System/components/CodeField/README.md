# CodeField

只读的等宽字段，带复制按钮：CLI 示例、数据库路径、API 地址、访问令牌、远端路径。

**Props**：`value`、`icon`、`copy`（默认显示复制按钮）、`reveal`（“在 Finder 中显示”按钮，用于本地路径）、`masked`（令牌默认遮挡，可切换显示）、`extra`（额外按钮，如“重新生成”）。

- 文字用 `code-small`，超长省略，悬停显示完整值（遮挡时除外）。
- 复制后显示 `Hud`“已复制”。
