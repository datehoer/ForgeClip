# ProgressBar

细进度条，用于 SSH 上传、导入导出、同步和 AI 处理。

**Props**：`value`（0–1；省略为不确定进度）、`label`（无障碍名称）。

- 填充 `accent`，轨道 `progress-track`，高 6px，圆角 `radius-full`。
- 不确定进度的动画在“减少动态效果”下停止。
