# FormRow

设置表单的一行：左侧标签与说明，右侧控件。多行放进 `FormGroup` 卡片。

**Props**：`label`、`description`、`warning`（仅在确需额外条件时使用，`warning` 色）、`stacked`（控件换到下一行占满宽度，用于 `CodeField`）、`children`。`FormGroup`：`title`、`footnote`、`children`。

- 标签用名词或动词短语，不加冒号；说明写结果而不是操作。
- 数字输入用 `.fc-number`（右对齐，72px）。
- 行中也可以放 `DeviceRow`、`PluginRow`、`ExclusionList`。
