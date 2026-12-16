# StatusBar

监听状态条：状态圆点 + 状态文字，后接轮询、已记录、跳过计数。用在菜单栏窗口底部。

**Props**：`state`（`listening` / `paused` / `error`）、`stateLabel`（错误时写具体原因）、`polled`、`recorded`、`skipped`、`children`。

- 监听中 `success`、已暂停 `warning`、出错 `danger`；颜色之外始终有文字。
