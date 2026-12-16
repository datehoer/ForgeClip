# RemoteUpload

SSH 图片智能粘贴的状态卡：在 Termius 等终端里粘贴图片时，先把图片上传到远端主机，再把远端路径粘贴到终端。

**Props**：`state`（`uploading` / `done` / `error`）、`host`、`app`（目标终端）、`size`、`progress`（0–1）、`path`（完成后的远端路径）、`error`、`thumbnail`。

- 出现在光标附近的浮层中，完成后 2 秒自动消失；失败则保留，提供“重试”和“改为粘贴图片”。
- 远端路径用 `CodeField` 展示，可再次复制。
