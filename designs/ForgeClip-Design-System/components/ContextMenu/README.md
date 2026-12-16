# ContextMenu

记录的右键菜单（也可用 ⌃ 点按），汇集单条操作：粘贴、纯文本粘贴、复制、置顶、AI 处理 ▸、上传到远端并粘贴路径、导出图片…、删除。

**Props**：`kind`（决定哪些项可用：上传、导出仅图片可用）、`items`（覆盖默认：`{label, shortcut, submenu, disabled, destructive, highlighted, onClick}` 或 `'-'` 分隔线）。

- 高亮项用 `accent` + `on-accent`；“删除”用 `danger` 文字，放在最后一组。
- 不可用的项保留并置灰（`ink-disabled`），不要隐藏，让用户知道功能存在。
- 快捷键右对齐，用 `ink-secondary`。
