# SwiftUI 实现对照

这份设计已落实到运行中的 macOS App 源码。HTML 原型供视觉与交互评审；生产界面使用系统颜色、SwiftUI 控件和 SF Symbols。

| 设计区域 | SwiftUI 入口 | 当前状态 |
| --- | --- | --- |
| 颜色与类型 | `Sources/ForgeClipApp/ForgeClipStyle.swift` | 已改为 Forge 橙、柔和选中态、系统实色背景；内容类型标记已中文化。 |
| 菜单栏窗口 | `Sources/ForgeClipApp/MenuBarContentView.swift` | 已改为文字品牌、搜索、紧凑列表、已选记录操作栏和中文监听状态。 |
| 历史面板 | `Sources/ForgeClipApp/HistoryPanelController.swift` | 已改为中文侧栏、记录行、详情和底部状态；增加单条删除确认。 |
| 单条删除 | `Sources/ForgeClipAppSupport/HistoryMenuModel.swift` | 已封装 `ClipService.delete(id:)`，删除后刷新并重建选择；图片资源沿用核心删除逻辑清理。 |
| 设置窗口 | `Sources/ForgeClipApp/SettingsView.swift` | 已保留已接通的历史、快捷键、敏感检测与排除应用设置；新增只读开发者页展示 CLI 能力与数据位置。 |
| 数据准确性 | `Sources/ForgeClipAppSupport/HistoryMenuModel.swift`、`Sources/ForgeClipCore/SQLiteClipStore.swift` | 分类仍只筛选已分页加载的项目；新版避免显示分类全库总数。未来若需要全库分类计数，再增加数据库级查询。 |

## 交互状态

- 搜索：空白、命中、无结果、读取错误、分页加载。
- 记录：文本、代码/JSON、链接、图片、置顶；选中与未选中。
- 操作：复制、普通粘贴、纯文本粘贴、置顶、单条删除、全部清空。
- 监听：运行、暂停、启动失败；状态文本与颜色同时提示。
- 设置：默认值、编辑、无效数字、保存成功、保存失败、重新载入。

## 仍需验收

- 真正的 macOS 窗口布局、浮动面板中“设置”入口及辅助功能权限行为，尚未完成手工 UI 验收。
- 当前普通粘贴和纯文本粘贴对文本写入相同的纯文本数据；菜单中仍保留两种操作入口以兼容快捷键，后续可合并或补充差异化处理。

## 未纳入范围

SSH 图片智能粘贴、AI、导入导出、云同步和额外的 Agent API。当前“选择后自动粘贴”“显示来源应用”“登录时启动”尚未接通，因此新设计稿没有把它们作为可用设置展示。
