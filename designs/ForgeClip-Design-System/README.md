ForgeClip 是一个常驻 macOS 菜单栏的本地剪贴板历史工具：自动记录文本、富文本和图片，用键盘搜索、预览、粘贴和置顶；支持 AI 处理、iCloud 与局域网同步、SSH 图片智能粘贴、插件、CLI 和 Agent API。这套设计系统覆盖它的全部界面：浮动历史面板、菜单栏窗口、设置窗口、关于窗口，以及右键菜单、上传状态等浮层。目标是一个完全原生的 macOS（Sonoma 风格）应用。

## 设计原则

- **完全原生。** 控件尺寸、13px 系统字号、浅色/深色外观、窗口层级都遵循 macOS。能用系统控件和习惯表达的，不自造样式。品牌只出现在 App 图标、菜单栏图标和强调色上。
- **键盘优先。** 面板打开即可输入；常用操作都有快捷键，并用 `KeyCap` 如实标出。
- **本地优先，说清数据去向。** 默认一切在本机。任何会把内容带离本机的功能（iCloud 同步、SSH 上传、云端 AI 模型）都要在界面上写明去向，首次使用时确认。
- **设置即时生效。** 没有“保存”按钮，不要求重启。

## 文案（中文 / English）

- 界面同时提供简体中文和英文，由 设置 › 通用 › 语言 选择（跟随系统 / 简体中文 / English）。组件通过 `ForgeClip.Locale` 取得当前语言；两种语言的文案必须同时提供。
- 产品名始终写作 `ForgeClip`，不翻译。技术名词两种语言都保留原文：JSON、Shell、URL、SSH、AI、CLI、Bundle ID、SQLite。
- 中文按钮用动词短语，不加句号；英文按 macOS 习惯用标题式大写：“纯文本粘贴 / Paste as Plain Text”“清空全部… / Clear All…”“恢复监听 / Resume”。
- 打开新窗口或还需进一步输入的操作加省略号 `…`（中英文都用单个字符 `…`）。
- 状态用简短描述：监听中 Listening、已暂停 Paused、同步中 Syncing、已复制 Copied、已跳过 Skipped。
- 时间用相对时间：刚刚 Just now、2 分钟前 2 min ago、昨天 Yesterday；超过一周显示日期（9月18日 / Sep 18）。
- 破坏性确认写清后果和范围：“将删除全部 128 条记录，包括 6 条置顶记录。此操作无法撤销。/ All 128 clips, including 6 pinned clips, will be deleted. This can’t be undone.”
- 不用 emoji，不用感叹号。
- **排版要容得下英文。** 英文通常比中文长 1.5–2.5 倍：按钮、菜单、弹出按钮宽度随内容；侧边栏和列表中的标签单行省略；不要写死文字容器的宽度。

## 色彩

- 强调色是 **ForgeClip 青**，取自 logo 的剪贴板夹。深色外观直接用品牌青 `accent` = #59dcce，上面的文字用 logo 的深石板色 `on-accent`；浅色外观把 `accent` 加深到 #0d7068，文字用白色。两种外观的对比度都满足要求。
- `accent` 用于：列表获得焦点时的选中行、`primary` 按钮、开关开启、右键菜单高亮项、置顶图钉、进度条、焦点环。不要用它做大面积背景。
- 置顶记录、筛选栏当前项、AI 结果区用 `accent-soft` 浅底；以强调色显示的文字（已置顶、链接、同步中、当前项计数）用 `accent-text`。
- 品牌色 `brand-teal` `brand-teal-bright` `brand-slate` `brand-slate-mid` `brand-paper` 与 logo 一致，只用于 logo 周边、关于窗口、封面和引导插图。`brand-teal` 在白底上对比度只有 1.6:1，不能用作文字或控件色。
- 底色从后到前分四层：`window`（窗口、工具栏、页脚）→ `sidebar`（筛选栏）→ `surface`（列表、输入框）→ `surface-raised`（预览区、表单卡片、菜单、对话框）。中性灰保持 macOS 原样，不带青色。
- 文字只有三级：`ink`、`ink-secondary`（来源、时间、说明、占位符）、`ink-disabled`（仅禁用控件）。前两者在所有底色上 ≥4.5:1。
- 列表失去焦点时，选中行改用 `selection-inactive`，文字保持 `ink`。
- 状态色 `success`（监听中、在线）、`warning`（已暂停、跳过）、`danger`（删除、清空、错误）总是和文字或图标一起出现。
- 类型色 `kind-*` 只用于类型图标。
- 分隔线用 `separator`；输入框、按钮、开关的描边用 `border-control`（≥3:1）。

## 字体

- 使用系统字体：`sans` 是 SF Pro，中文回退到苹方；`mono` 是 SF Mono。不打包字体文件。
- 正文 `body`（13/18）是默认字号；列表第二行和说明用 `callout`（12/16）；计数和元数据用 `caption`（11/14），不要再小。
- 标题三级：`title-window`（窗口标题、对话框）、`headline`（分组标题）、`title-large`（关于窗口、空状态）。
- 代码、JSON、Shell、日志的内容用 `code`；Bundle ID、路径、令牌、哈希用 `code-small`。

## 间距、圆角与尺寸

- 4px 网格：`space-1` 到 `space-8`。面板内边距 `space-4`，列表行横向 `space-3`，设置窗口内边距 `space-5`，设置分组之间 `space-5`。
- 圆角按容器层级递增：`radius-xs` 用于键帽和徽标；`radius-sm` 用于按钮、输入框、列表行；`radius-md` 用于预览区和表单卡片；`radius-lg` 用于面板、菜单栏窗口、对话框和浮层；开关和状态点用 `radius-full`。右键菜单使用系统的 8px 圆角。
- 固定尺寸来自 `size` 令牌：
  - 控件高度 `control-md` 28 / `control-sm` 22
  - 列表行 `row-clip` 52
  - 侧边栏 `sidebar-width` 176
  - 历史面板 `panel-width` × `panel-height` = 760 × 480
  - 菜单栏窗口 `menubar-width` 360
  - 设置窗口 `settings-width` 640
  - 菜单最小宽度 `menu-width` 232

## 层次与阴影

- 浮动面板、菜单栏窗口、设置窗口和关于窗口用 `shadow-panel`；对话框、HUD 和上传状态卡用 `shadow-dialog`；右键菜单用 `shadow-menu`；按钮、分段控件和开关滑块用 `shadow-control`。
- 除此之外不加阴影，层次靠底色和 `separator` 区分。对话框背后铺 `scrim`。

## 交互状态

- 悬停：行和 `plain` 按钮叠加 `fill-hover`。
- 选中：列表有焦点时用 `accent` + `on-accent`，失焦时用 `selection-inactive`。菜单高亮与此相同。
- 键盘焦点：2px 实线 `focus-ring`，外扩 1px。不要去掉焦点环。
- 禁用：文字和图标 `ink-disabled`。菜单里的不可用项保留并置灰，不要隐藏。
- 动效只用系统级的短过渡：开关 150ms，HUD 约 1 秒淡出，面板和窗口用系统动画，进度条在“减少动态效果”下停止动画。

## 功能与界面对照

| 功能 | 界面 |
| --- | --- |
| 历史浏览、搜索、筛选（含富文本） | `HistoryPanel`、`Sidebar`、`SearchField`、`ClipRow`、`EmptyState` |
| 预览、粘贴、纯文本粘贴、置顶 | `PreviewPane`、`KeyCap` |
| 单条删除（⌘⌫，可 ⌘Z 撤销） | `PreviewPane` 删除按钮、`ContextMenu`、`Hud` |
| 清空全部历史 | 设置 › 隐私、`ConfirmDialog` |
| 右键操作汇总 | `ContextMenu` |
| AI 处理（默认本地模型） | `AiActions`、设置 › AI |
| iCloud 同步、局域网同步 | 设置 › 同步、`DeviceRow` |
| SSH 图片智能粘贴 | `RemoteUpload`、设置 › SSH |
| 插件 | 设置 › 插件、`PluginRow` |
| CLI、Agent API（HTTP / Unix Socket）、导入导出、数据位置 | 设置 › 开发者、`CodeField` |
| 登录时启动、语言、快捷键、自动粘贴、显示来源应用 | 设置 › 通用、`PopUpButton`、`ShortcutRecorder` |
| 菜单栏常驻、暂停/恢复监听 | `MenuBarWindow`、`StatusBar` |
| 关于、检查更新 | `AboutWindow` |

## 图标与品牌素材

- **App 图标**：`assets/Logos/forgeclip-app-icon.png`。用于 Dock、关于窗口（96px）、确认对话框（48px）、菜单栏窗口标题（20px）。不改色、不裁切、不加外框。
- **菜单栏图标**：`assets/Icons/menubar-template.png`。黑色透明底，在 App 中作为模板图像使用，由系统自动着色。`menubar-template-white.png` 只用于网页预览模拟深色菜单栏。
- **界面图标**：App 中使用 SF Symbols（线性、regular 字重），尺寸 16px（`icon-sm`）；类型图标放在 28px 方块（`icon-md`）里。本设计系统预览中的图标是按 SF Symbols 风格手绘的替代图形（`ForgeClip.Icon`），实现时请换成对应的 SF Symbol：

  | 用途 | SF Symbol |
  | --- | --- |
  | 记录类型 | `doc.plaintext`、`textformat`、`chevron.left.forwardslash.chevron.right`、`curlybraces`、`link`、`terminal`、`list.bullet.rectangle`、`text.bubble`、`photo` |
  | 记录操作 | `pin`、`magnifyingglass`、`doc.on.doc`、`doc.on.clipboard`、`trash`、`wand.and.stars` |
  | 设置页签 | `gearshape`、`hand.raised`、`arrow.triangle.2.circlepath`、`puzzlepiece.extension` |
  | 设备与主机 | `laptopcomputer`、`desktopcomputer`、`server.rack` |
  | 文件与数据 | `folder`、`square.and.arrow.up`、`square.and.arrow.down`、`lock`、`eye` |

## 组件一览

- 控件：`Button`、`PopUpButton`、`SearchField`、`Toggle`、`SegmentedControl`、`KeyCap`、`ShortcutRecorder`
- 内容：`ClipRow`、`PreviewPane`、`KindIcon`、`KindBadge`、`EmptyState`
- 导航：`Sidebar`、`ContextMenu`、`SettingsToolbar`
- 表单：`FormRow`（配合 `FormGroup`）、`CodeField`、`ExclusionList`
- 反馈：`StatusBar`、`ProgressBar`、`Hud`、`ConfirmDialog`、`RemoteUpload`
- 功能：`AiActions`、`DeviceRow`、`PluginRow`
- 页面：`HistoryPanel`、`MenuBarWindow`、`SettingsWindow`、`AboutWindow`
- 语言：用 `h(ForgeClip.Locale, {lang: 'en'}, …)` 包裹即可切换为英文；默认是简体中文。
