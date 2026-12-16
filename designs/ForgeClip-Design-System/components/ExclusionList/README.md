# ExclusionList

macOS 表格式列表，底部带 +/− 按钮，用于“排除的应用”。

**Props**：`apps`（`{name, bundleId}`）、`selectedIndex`、`label`。

- 显示应用名（按界面语言）和 Bundle ID（`code-small`）；添加时用系统应用选择器，而不是手输 Bundle ID。
- 未选中任何行时 − 按钮禁用。
