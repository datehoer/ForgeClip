# DeviceRow

设备或主机的一行：图标、名称、说明、状态。用于同步设备列表（iCloud / 局域网）和 SSH 主机列表。

**Props**：`name`、`detail`、`status`（`current` 本机 / `online` / `syncing` / `offline`）、`icon`（`laptop` `desktop` `server`）、`children`（右侧额外控件）。

- 状态颜色：在线 `success`、同步中 `accent-text`（带旋转箭头图标）、离线 `ink-secondary`；始终有文字。
