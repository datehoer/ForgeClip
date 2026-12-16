# PreviewPane

选中记录的详细预览：头部类型徽标、置顶标记、AI 与删除按钮；中部完整内容（文本、等宽代码、富文本或图片）；元数据；底部操作。

**Props**：`clip` — `{kind, content, html, imageSrc, source, bundleId, size, copies, pastes, time, pinned}`；`onPaste`、`onPastePlain`、`onUpload`（图片）、`onCopy`、`onPin`、`onDelete`、`onAi`（`false` 隐藏 AI 按钮）；`children` 放在内容下方（如 `AiActions`）；`actions={false}` 隐藏操作栏。

- 文本类记录的第二个按钮是“纯文本粘贴”：去掉富文本格式后粘贴。图片记录换成“上传并粘贴路径”（SSH 图片智能粘贴）。
- 富文本用 `html` 渲染，只显示基本格式（标题、粗体、链接、列表）。
- 删除单条记录不需要确认，但要显示 `Hud`“已删除”，并支持 ⌘Z 撤销。
