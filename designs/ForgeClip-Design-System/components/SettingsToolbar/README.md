# SettingsToolbar

设置窗口顶部的工具栏页签（macOS Settings 样式）：通用、隐私、同步、AI、SSH、插件、开发者。

**Props**：`value`（页签 id：`general` `privacy` `sync` `ai` `ssh` `plugins` `developer`）、`onChange(id)`。

- 图标在上、名称在下；当前页签用 `fill-hover` 底和 `accent-text`。
- 窗口标题跟随当前页签名称。
