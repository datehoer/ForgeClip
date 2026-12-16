# ConfirmDialog

macOS 警告框样式的确认对话框（顶部显示 App 图标），用于不可撤销的操作。

**Props**：`title`（问句）、`message`（后果，写明数量和范围）、`confirmLabel`、`cancelLabel`、`destructive`（默认 `true`）、`onConfirm`、`onCancel`。

- 确认按钮重复动作本身（“清空全部 / Clear All”），不用“好 / OK”。
- esc 等同取消；默认焦点在“取消”。
