# MenuBarWindow

点击菜单栏图标弹出的窗口：搜索、最近记录、加载更多、监听状态与计数，以及暂停/恢复、设置、退出。预览顶部模拟了菜单栏，展示菜单栏图标（模板图像，浅色为黑、深色为白）。

**Props**：`clips`、`state`（`listening` / `paused`）、`polled`、`recorded`、`skipped`。

- 宽度 `menubar-width`（360px），显示 4–6 条，其余通过“加载更多”或历史面板查看。
- 数据库路径移到设置 › 开发者 › 数据，不在这里显示。
