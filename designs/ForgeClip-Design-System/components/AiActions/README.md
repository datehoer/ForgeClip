# AiActions

对当前记录做 AI 处理：总结、翻译（中 ⇄ 英）、格式化、解释命令。显示在 `PreviewPane` 内容下方，或从右键菜单“AI 处理 ▸”进入。

**Props**：`state`（`idle` / `running` / `done`）、`actions`（`{id,label}`）、`active`、`result`、`mono`（结果为代码时）、`model`（模型名徽标，默认“本地模型 / Local Model”）。

- 徽标上的锁形图标说明内容在本机处理；改用云端模型时，徽标写明服务名，并在首次使用时确认。
- 结果区用 `accent-soft` 底色；操作：粘贴结果（primary）、存为新记录、复制。
- 不用渐变、星光等“AI 装饰”；图标用魔杖。
