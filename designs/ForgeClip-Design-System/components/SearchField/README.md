# SearchField

搜索框，匹配记录内容、类型和来源应用。面板打开时自动聚焦。

**Props**：`value` + `onChange(text)` 或 `defaultValue`、`placeholder`（默认“搜索内容、类型或来源应用 / Search content, type, or app”）、`shortcut`（右侧键帽，默认 `⌘F`；`false` 隐藏）、`autoFocus`。

- 输入即搜索；回车在面板中的含义是“粘贴选中项”。
- 焦点在搜索框时，列表选中行切换为 `selection-inactive` 底色。
- 搜索和类型筛选在数据库侧完成，结果计数反映全部历史，而不只是已加载的记录。
