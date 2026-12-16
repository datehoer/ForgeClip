# Toggle

macOS 开关，用于设置中立即生效的二元选项。

**Props**：`checked`、`onChange(next)`、`label`（必填，无障碍名称）、`disabled`。

- 开启时轨道为 `accent`，滑块为 `on-accent`；关闭时轨道为 `fill-track`。
- 放在 `FormRow` 右侧，由行标签说明含义；开关旁不另写“开/关”。
- 设置即时生效，不需要“保存”按钮，也不要求重启。
