# ForgeClip PRD（产品需求文档）

**项目代号**：ForgeClip  
**产品类型**：macOS 原生桌面应用（菜单栏 + 快捷键驱动 + CLI/Agent 接口）  
**目标用户**：软件开发者、AI 工程师、本地 Agent 工作流用户  
**版本**：v0.1  
**日期**：2026-05-20  
**状态**：可执行版 PRD  
**作者**：ForgeClip 团队

---

## 1. 产品一句话定位

**ForgeClip 是一个面向开发者和本地 Agent 工作流的私有剪贴板上下文中心。**

它不是单纯的剪贴板历史工具，而是把开发者日常复制的代码、JSON、错误日志、Prompt、命令行输出等内容，沉淀成可搜索、可复用、可处理、可被本地 Agent 调用的上下文资产。

---

## 2. 背景与问题

macOS 原生剪贴板只能保留最近一次复制的内容。对于普通用户来说，这可能只是轻微不便；但对开发者和 AI 工程师来说，剪贴板经常承载高价值上下文：

- 代码片段
- 错误日志
- JSON / YAML / SQL
- Shell 命令
- Prompt
- 配置文件
- API 返回结果
- Git diff / PR 描述
- AI 工具输出内容

现有剪贴板工具大多解决的是“历史记录”和“快速粘贴”，但没有很好解决开发者场景里的几个核心问题：

1. **开发者内容不可理解**  
   普通剪贴板工具只保存文本，不理解代码、JSON、日志、Prompt 等内容类型。

2. **AI 处理缺少本地化能力**  
   很多 AI 功能依赖云端，不适合处理包含 token、代码、内部日志、公司数据的内容。

3. **不能被 Agent 调用**  
   Codex、Claude Code、OpenClaw、本地脚本、Slack bot 等 Agent 工作流很难直接访问剪贴板历史。

4. **隐私风险高**  
   剪贴板可能包含密码、API Key、公司代码、内部 URL、SSH 信息。默认上云或同步到第三方服务存在风险。

5. **多设备开发工作流割裂**  
   用户可能同时使用个人 Mac 和公司 Mac，希望低延迟、局域网、本地优先地同步常用片段，但不希望依赖云端。

因此，ForgeClip 的核心机会不是“再做一个 Paste / Maccy”，而是做一个更适合开发者和 Agent 工作流的本地上下文基础设施。

---

## 3. 产品目标

### 3.1 短期目标：v0.1

在 1-2 周内做出一个可以日常替代 Maccy 的基础版本：

- 稳定监听剪贴板文本变化
- 保存剪贴板历史
- 支持搜索、Pin、快速粘贴
- 支持排除敏感 App
- 提供最小 CLI，让本地 Agent 可以读取最近剪贴板内容

v0.1 的目标不是完整 AI 产品，而是先验证：

> “我是否愿意每天打开 ForgeClip，而不是继续用普通剪贴板工具？”

### 3.2 中期目标：v0.2 - v0.3

围绕开发者场景增强：

- JSON 格式化
- 代码/日志/Prompt 类型识别
- Snippet 管理
- Stack Paste
- CLI / HTTP Agent 接口
- 基础本地 AI 处理

### 3.3 长期目标：v1.0

成为开发者本地工作流中的“剪贴板上下文中枢”：

- 可被 Codex / OpenClaw / Claude Code / 自研 Agent 调用
- 支持本地 AI 总结、清洗、转换
- 支持局域网多 Mac 同步
- 支持敏感内容保护
- 支持可扩展脚本动作

---

## 4. 非目标

ForgeClip 不追求成为：

- 通用消费者剪贴板工具
- 云端同步笔记工具
- 团队知识库
- Raycast 替代品
- 全功能 AI IDE
- 密码管理器
- 跨平台剪贴板同步工具

ForgeClip 的核心边界是：

> 本地优先、开发者优先、剪贴板上下文优先。

---

## 5. 目标用户

### 5.1 核心用户画像

**用户类型**：开发者 / AI 工程师 / Agent 工作流使用者

**典型行为**：

- 高频复制代码、日志、Prompt、JSON
- 同时使用 IDE、Terminal、浏览器、ChatGPT、Codex、Slack 等工具
- 经常需要回找刚刚复制过的内容
- 经常把错误日志交给 AI 分析
- 希望本地 Agent 能访问最近上下文
- 对隐私、安全、公司数据较敏感

### 5.2 次级用户画像

- 数据工程师
- DevOps / SRE
- 产品经理中的重度 AI 工具用户
- 独立开发者
- 开源项目维护者

---

## 6. 核心使用场景

### 场景 1：找回刚刚复制过的代码

用户复制了一段代码，又复制了其他内容，原来的代码被系统剪贴板覆盖。用户按下快捷键，搜索关键词，找到历史记录并重新粘贴。

**价值**：解决基础剪贴板历史问题。

### 场景 2：复制错误日志后快速定位

用户复制一段错误日志，ForgeClip 识别为日志类型。用户可以后续通过搜索或 AI 动作快速总结错误原因。

**v0.1**：先保存并可搜索。  
**v0.3**：支持本地 AI 总结。

### 场景 3：复制 JSON 后格式化

用户复制一段压缩 JSON，ForgeClip 识别为 JSON。用户可以执行“格式化 JSON”，再粘贴到编辑器或文档里。

**v0.2 功能**。

### 场景 4：把最近剪贴板内容提供给 Agent

用户在 Terminal 或 Codex 中运行：

```bash
forgeclip recent --limit 5
forgeclip get <id>
forgeclip search "error"
```

Agent 可以读取最近剪贴板上下文，用于分析、总结、生成代码或调试。

**v0.1 提供最小 CLI，v0.3 完善 Agent 接口。**

### 场景 5：长期沉淀 Prompt / Snippet

用户把高频使用的 Prompt、Shell 命令、代码片段 Pin 起来，之后可以通过快捷键或 CLI 快速调用。

**v0.1 支持 Pin，v0.2 增强 Snippet。**

---

## 7. 产品差异化

| 维度 | 普通剪贴板工具 | ForgeClip |
|---|---|---|
| 目标用户 | 通用用户 | 开发者 / AI 工程师 |
| 内容理解 | 基础文本 | 代码、JSON、日志、Prompt 类型识别 |
| AI 能力 | 云端或无 | 本地 AI 优先 |
| Agent 集成 | 基本没有 | CLI / HTTP / Unix Socket |
| 隐私策略 | 不透明或依赖云 | 默认本地、可排除 App、可跳过敏感内容 |
| 工作流定位 | 粘贴工具 | 本地上下文中心 |
| 同步方式 | iCloud / 云端 | 后续支持局域网同步 |

---

## 8. 版本范围

## 8.1 v0.1 MVP 范围

v0.1 只做最小闭环：

> 复制 → 记录 → 搜索 → 选择 → 粘贴 → CLI 可读取

### v0.1 Must Have

| 功能 | 描述 | 优先级 |
|---|---|---|
| 剪贴板监听 | 使用 NSPasteboard + changeCount 轮询监听文本变化 | P0 |
| 文本历史存储 | 保存纯文本剪贴板历史 | P0 |
| 去重 | 相同内容不重复保存，更新时间和使用次数 | P0 |
| 全局快捷键 | 默认 `⌘ + Shift + V` 唤起面板 | P0 |
| 历史面板 | 展示最近剪贴板记录 | P0 |
| 搜索 | 支持关键词模糊搜索 | P0 |
| 粘贴 | 选中条目后写回剪贴板并粘贴 | P0 |
| Pin | 固定常用条目 | P0 |
| 排除 App | 支持配置不记录的 App | P0 |
| 设置面板 | 管理快捷键、排除 App、最大历史数 | P0 |
| CLI recent | 输出最近 N 条剪贴板内容 | P0 |
| CLI get | 根据 id 获取某条内容 | P0 |
| CLI search | 搜索历史记录 | P0 |

### v0.1 Should Have

| 功能 | 描述 | 优先级 |
|---|---|---|
| 类型粗识别 | text / code / json / url / log | P1 |
| 纯文本粘贴 | 清除格式后粘贴 | P1 |
| 最大保存长度 | 超过长度的内容截断或跳过 | P1 |
| 敏感关键词跳过 | password、secret、token、api_key 等可选跳过 | P1 |
| 最近使用排序 | 按复制时间、粘贴次数辅助排序 | P1 |

### v0.1 不做

| 功能 | 原因 |
|---|---|
| 图片保存 | 存储和预览复杂度较高，先不影响主链路 |
| 富文本保存 | pasteboard 类型复杂，容易拖慢 MVP |
| 本地 AI | 先完成基础工具闭环，再接 Ollama |
| 局域网同步 | 需要处理发现、认证、冲突、加密，后置 |
| Touch ID | 安全功能后置 |
| JavaScript 插件系统 | 扩展能力后置 |
| gRPC | 初期没有必要，CLI + HTTP 足够 |
| iCloud 同步 | 不符合本地优先初衷 |
| iOS 客户端 | 非核心 |

---

## 9. 功能需求详述

## 9.1 剪贴板监听

### 描述

应用常驻后台，通过 NSPasteboard 监听系统剪贴板变化。

### 技术方案

- 使用 `NSPasteboard.general`
- 使用 Timer 轮询 `changeCount`
- 只在 `changeCount` 变化时读取内容
- v0.1 只读取 `string(forType: .string)`

### 验收标准

- 复制普通文本后 1 秒内出现在 ForgeClip 历史里
- 连续复制多条内容不会丢失
- 相同内容不会重复创建多条记录
- 应用重启后历史仍然存在

---

## 9.2 历史记录存储

### 描述

将剪贴板内容持久化到本地 SQLite。

### 存储策略

- 默认保存最近 1000 条
- 用户可配置最大保存条数：100 / 500 / 1000 / 5000 / 无限
- 超过上限时删除最旧且未 Pin 的内容
- Pin 内容不自动删除

### 验收标准

- 应用退出重启后数据不丢失
- 超过最大数量后自动清理旧数据
- Pin 内容不会被自动清理

---

## 9.3 去重逻辑

### 描述

避免重复复制同一内容时产生大量重复条目。

### 规则

- 对文本内容计算 hash
- 如果 hash 已存在：
  - 更新 `last_copied_at`
  - 增加 `copy_count`
  - 移动到列表顶部
- 如果 hash 不存在：
  - 创建新 ClipItem

### 验收标准

- 复制同一段文本 10 次，只出现一条记录
- 该记录的复制次数正确增加
- 该记录移动到最近位置

---

## 9.4 历史面板

### 描述

用户按快捷键唤起一个轻量浮动面板，展示剪贴板历史。

### UI 要求

每条记录展示：

- 内容预览，最多 3 行
- 类型标识，例如 Text / JSON / Code / URL
- 来源 App，可选显示
- 时间，例如 2m ago / 1h ago
- Pin 状态

### 交互

- 上下键选择
- Enter 粘贴
- Cmd + Enter 纯文本粘贴
- Cmd + F 聚焦搜索
- Cmd + P Pin / Unpin
- Esc 关闭

### 验收标准

- 唤起面板耗时体感小于 100ms
- 搜索时不卡顿
- 键盘可完成主要操作
- 不依赖鼠标也能使用

---

## 9.5 搜索

### 描述

支持对剪贴板内容进行快速搜索。

### v0.1 搜索范围

- 内容全文
- 类型
- 来源 App

### 搜索能力

- 关键词匹配
- 大小写不敏感
- 简单模糊匹配
- Pin 内容优先展示

### 技术方案

- SQLite FTS5
- 或 v0.1 先用简单 LIKE，数据量扩大后切 FTS5

### 验收标准

- 1000 条历史内搜索结果响应明显小于 200ms
- 可以搜索代码变量名、错误关键词、URL 片段

---

## 9.6 粘贴行为

### 描述

用户选择历史条目后，ForgeClip 将内容写回系统剪贴板，并触发粘贴。

### 粘贴模式

| 模式 | 描述 |
|---|---|
| 普通粘贴 | 写回剪贴板后模拟 Cmd + V |
| 纯文本粘贴 | 清理格式后写回文本再粘贴 |

v0.1 由于只保存纯文本，普通粘贴和纯文本粘贴差异较小，但交互入口先保留。

### 验收标准

- 在 VS Code、Terminal、Chrome、Slack、ChatGPT 输入框中可以正常粘贴
- 粘贴后系统剪贴板内容变为所选历史内容
- 不出现重复粘贴或粘贴失败

---

## 9.7 Pin / 收藏

### 描述

用户可以固定高价值内容，例如 Prompt、命令、代码片段。

### 行为

- Pin 内容优先展示
- Pin 内容不会被自动清理
- 可以在搜索中筛选 Pin 内容

### 验收标准

- Pin 状态重启后保留
- 超出历史数量限制时 Pin 不被删除

---

## 9.8 排除 App

### 描述

用户可以配置哪些 App 的剪贴板内容不被记录。

### 默认排除建议

- 1Password
- Bitwarden
- KeePassXC
- Apple Passwords
- Keychain Access
- 系统登录窗口相关进程

### 实现方式

复制时读取当前前台 App 的 bundle id，并判断是否在排除列表中。

### 验收标准

- 从排除 App 复制内容不会进入历史
- 用户可以在设置里新增 / 删除排除 App
- 排除策略重启后保留

---

## 9.9 敏感内容保护

### 描述

v0.1 提供基础敏感内容跳过能力，降低误保存密钥、密码、token 的风险。

### 默认敏感关键词

- password
- passwd
- pwd
- secret
- token
- api_key
- apikey
- private_key
- access_key
- refresh_token
- bearer
- authorization
- ssh-rsa
- ssh-ed25519

### 策略

用户可选择：

| 策略 | 描述 |
|---|---|
| 关闭 | 不检测敏感内容 |
| 提醒 | 保存前提示，v0.1 可不做 |
| 跳过 | 默认策略，命中敏感模式则不保存 |

v0.1 推荐默认：**开启跳过**。

### 验收标准

- 复制疑似 API Key 时不进入历史
- 用户可以关闭此功能
- 不误删用户已经 Pin 的正常内容

---

## 9.10 CLI 接口

### 描述

提供最小命令行工具，方便开发者和 Agent 读取剪贴板历史。

### v0.1 命令

```bash
forgeclip recent --limit 10
forgeclip get <id>
forgeclip search "keyword" --limit 10
forgeclip pin <id>
forgeclip unpin <id>
forgeclip clear --older-than 30d
```

### 输出格式

默认输出人类可读格式，支持 JSON：

```bash
forgeclip recent --limit 5 --json
```

示例 JSON：

```json
[
  {
    "id": "clip_abc123",
    "type": "json",
    "preview": "{\"error\":\"timeout\"}",
    "source_app": "Terminal",
    "created_at": "2026-05-20T12:00:00Z",
    "is_pinned": false
  }
]
```

### 验收标准

- CLI 可以读取主 App 存储的数据
- Agent 可以通过 CLI 获取最近内容
- 输出 JSON 可被 jq 或脚本处理

---

## 10. 数据模型

## 10.1 ClipItem

```text
ClipItem
- id: String
- content: String
- content_hash: String
- content_type: String
- source_app_name: String?
- source_bundle_id: String?
- created_at: Date
- updated_at: Date
- last_copied_at: Date
- last_pasted_at: Date?
- copy_count: Int
- paste_count: Int
- is_pinned: Bool
- is_favorite: Bool
- tags: [String]
- ai_summary: String?
- metadata_json: String?
```

### 字段说明

| 字段 | 说明 |
|---|---|
| id | 唯一 ID |
| content | 原始文本内容 |
| content_hash | 用于去重 |
| content_type | text / code / json / url / log / prompt |
| source_app_name | 来源 App 名称 |
| source_bundle_id | 来源 App bundle id |
| created_at | 首次记录时间 |
| updated_at | 最近更新时间 |
| last_copied_at | 最近复制时间 |
| last_pasted_at | 最近粘贴时间 |
| copy_count | 被复制记录次数 |
| paste_count | 被粘贴次数 |
| is_pinned | 是否固定 |
| is_favorite | 是否收藏，v0.1 可暂不展示 |
| tags | 标签，v0.2 使用 |
| ai_summary | AI 总结，v0.3 使用 |
| metadata_json | 扩展字段 |

---

## 10.2 AppExclusion

```text
AppExclusion
- id: String
- app_name: String
- bundle_id: String
- enabled: Bool
- created_at: Date
```

---

## 10.3 Settings

```text
Settings
- max_history_count: Int
- max_content_length: Int
- launch_at_login: Bool
- record_sensitive_content: Bool
- enable_sensitive_detection: Bool
- default_hotkey: String
- paste_after_selection: Bool
- show_source_app: Bool
```

---

## 11. 内容类型识别

v0.1 做轻量类型识别，不追求完全准确。

| 类型 | 判断规则 |
|---|---|
| url | 以 http:// 或 https:// 开头，且能通过 URL 解析 |
| json | trim 后以 `{` 或 `[` 开头，并能 JSON parse |
| shell | 包含常见命令模式，例如 `git `、`docker `、`kubectl `、`npm `、`pnpm ` |
| log | 包含 error、exception、traceback、stack trace、failed 等关键词 |
| code | 包含函数、import、class、const、def、var、=> 等模式 |
| text | 默认类型 |

类型识别只作为 UI 提示和搜索过滤，不作为强逻辑依赖。

---

## 12. 隐私与安全设计

## 12.1 默认原则

ForgeClip 默认遵循以下原则：

1. **默认本地**：所有数据只存在本机。
2. **默认不上传**：不会自动调用云端服务。
3. **默认排除敏感 App**：密码管理器等默认不记录。
4. **默认跳过疑似敏感内容**：token、secret、private key 等不保存。
5. **用户可控**：用户可以查看、删除、清空所有历史。

---

## 12.2 敏感数据处理

### v0.1 策略

- 命中敏感 App：直接跳过
- 命中敏感关键词：直接跳过
- 超过最大长度：跳过或截断，默认跳过

### 后续增强

- Touch ID 解锁敏感历史
- 单条内容加密保存
- Keychain 存储加密密钥
- 临时模式：一段时间内不记录
- Incognito Mode：手动暂停记录

---

## 13. 非功能需求

## 13.1 性能

| 指标 | 目标 |
|---|---|
| 常驻内存 | v0.1 尽量 < 80MB，长期目标 < 50MB |
| 面板唤起 | 体感 < 100ms |
| 剪贴板检测延迟 | < 1s |
| 1000 条搜索 | < 200ms |
| App 启动 | < 2s |

## 13.2 稳定性

- 后台运行 24 小时不崩溃
- 睡眠唤醒后继续正常监听
- 剪贴板为空或内容异常时不崩溃
- 数据库损坏时可重建或备份恢复

## 13.3 兼容性

- macOS 14 Sonoma+
- Apple Silicon 优先
- Intel 尽量兼容，但不作为首要优化目标

## 13.4 可维护性

- Swift Package Manager 管理依赖
- 模块分层清晰
- 数据库 migration 可管理
- 日志可调试

---

## 14. 技术架构

## 14.1 总体架构

```text
+------------------------------+
|          SwiftUI App          |
|  Menu Bar / Panel / Settings |
+---------------+--------------+
                |
+---------------v--------------+
|       Clipboard Service       |
| NSPasteboard + changeCount    |
+---------------+--------------+
                |
+---------------v--------------+
|       Clip Processing         |
| Dedup / Type Detect / Privacy |
+---------------+--------------+
                |
+---------------v--------------+
|          Storage Layer        |
|        SQLite + GRDB          |
+---------------+--------------+
                |
+---------------v--------------+
|        External Access        |
|       CLI / Future HTTP       |
+------------------------------+
```

---

## 14.2 模块划分

| 模块 | 责任 |
|---|---|
| AppShell | 菜单栏、生命周期、启动配置 |
| ClipboardMonitor | 监听 NSPasteboard 变化 |
| ClipProcessor | 去重、类型识别、敏感检测 |
| Storage | SQLite / GRDB 数据访问 |
| SearchService | 历史搜索 |
| PasteService | 写回剪贴板并模拟粘贴 |
| SettingsService | 用户设置 |
| ExclusionService | 排除 App 逻辑 |
| CLI | 命令行读取和操作历史 |
| AgentServer | v0.3 本地 HTTP / Unix Socket |
| AIService | v0.3 Ollama / 本地模型处理 |

---

## 14.3 推荐技术栈

| 模块 | 技术 |
|---|---|
| UI | SwiftUI |
| 菜单栏 | MenuBarExtra |
| 浮动面板 | NSPanel / SwiftUI Window |
| 剪贴板 | NSPasteboard |
| 数据库 | SQLite + GRDB.swift |
| 搜索 | SQLite FTS5 / LIKE 起步 |
| 快捷键 | KeyboardShortcuts |
| CLI | Swift ArgumentParser |
| 本地 AI | Ollama HTTP API |
| 自动更新 | Sparkle，v1.0 后考虑 |
| 打包 | Xcode + Swift Package Manager |

---

## 15. Agent 接口设计

## 15.1 设计原则

Agent 接口必须满足：

- 简单
- 本地
- 可脚本化
- 可权限控制
- 可输出 JSON
- 不依赖云端

v0.1 先做 CLI，v0.3 再做 HTTP / Unix Socket。

---

## 15.2 CLI 命令草案

### 获取最近内容

```bash
forgeclip recent --limit 10 --json
```

### 搜索内容

```bash
forgeclip search "traceback" --limit 5 --json
```

### 获取指定内容

```bash
forgeclip get clip_abc123
```

### 只获取纯内容

```bash
forgeclip get clip_abc123 --raw
```

### 固定内容

```bash
forgeclip pin clip_abc123
```

### 清理历史

```bash
forgeclip clear --older-than 30d
```

---

## 15.3 未来 HTTP API 草案

```http
GET /clips/recent?limit=10
GET /clips/search?q=error&limit=10
GET /clips/{id}
POST /clips/{id}/pin
POST /clips/{id}/transform
```

### 权限策略

v0.3 以后考虑：

- 默认关闭 HTTP Server
- 只监听 localhost
- 首次访问需要用户授权
- 支持 token
- 可配置允许的调用方

---

## 16. AI 功能设计

## 16.1 AI 功能定位

AI 不是 v0.1 的核心。ForgeClip 的 AI 能力应该服务于开发者内容处理，而不是做泛用聊天助手。

推荐优先做：

| 功能 | 优先级 | 说明 |
|---|---|---|
| 错误日志总结 | P0 in AI Phase | 开发者高频刚需 |
| Prompt 优化 | P0 in AI Phase | 适合用户日常工作流 |
| JSON / 配置解释 | P1 | 对调试有帮助 |
| 代码解释 | P1 | 可以辅助理解片段 |
| 翻译 | P2 | 有用但不差异化 |
| 去注释 | P2 | 容易误伤代码 |
| 通用格式化 | P2 | 更适合调用 formatter 而不是 LLM |

---

## 16.2 AI 调用策略

- 默认使用 Ollama
- 默认只调用本地模型
- 用户明确开启后才允许云端模型
- AI 结果不自动覆盖原内容
- AI 结果可另存为新 ClipItem

---

## 16.3 推荐模型

| 模型 | 用途 |
|---|---|
| Qwen2.5-Coder | 代码解释、日志分析 |
| Gemma | 通用总结、轻量处理 |
| Llama | 通用本地推理 |

最终默认模型不应在 v0.1 决定，可在 v0.3 通过设置选择。

---

## 17. UI / UX 设计

## 17.1 主入口

- 菜单栏图标
- 全局快捷键
- 可选开机启动

---

## 17.2 历史面板布局

```text
+-------------------------------------+
| Search clips...                     |
+-------------------------------------+
| [PIN] Prompt: Code review template  |
|      2 hours ago · ChatGPT          |
+-------------------------------------+
| [JSON] { "error": "timeout" }      |
|      5 min ago · Terminal           |
+-------------------------------------+
| [CODE] function parseJob(...)       |
|      8 min ago · VS Code            |
+-------------------------------------+
```

---

## 17.3 设置页面

设置页面包含：

1. General
   - Launch at login
   - Default hotkey
   - Max history count

2. Privacy
   - Excluded apps
   - Sensitive content detection
   - Max content length
   - Pause recording

3. Developer
   - Enable CLI integration
   - Database location
   - Export / Import

4. AI，v0.3
   - Ollama endpoint
   - Default model
   - Enabled actions

---

## 18. 开发路线图

## Phase 0：技术验证，1 周

### 目标

验证核心技术是否可行。

### 交付物

- NSPasteboard 监听 Demo
- SQLite 存储 Demo
- 快捷键唤起面板 Demo
- CLI 读取数据库 Demo

### 完成标准

- 能记录文本剪贴板
- 能打开面板展示历史
- 能通过 CLI 打印最近内容

---

## Phase 1：v0.1 MVP，1-2 周

### 目标

做出可日常使用的基础剪贴板工具。

### 交付物

- 菜单栏 App
- 历史记录
- 搜索
- Pin
- 排除 App
- 设置面板
- CLI recent / get / search

### 完成标准

- 作者自己连续使用 3 天不想换回 Maccy
- 没有明显卡顿
- 没有严重数据丢失

---

## Phase 2：开发者增强，2 周

### 目标

让 ForgeClip 从普通剪贴板变成开发者剪贴板。

### 功能

- JSON 格式化
- 类型识别增强
- Stack Paste
- Snippet 分类
- 标签
- 导出 Markdown / JSON

---

## Phase 3：Agent 集成，2 周

### 目标

让本地 Agent 可以安全调用 ForgeClip。

### 功能

- CLI 完善
- 本地 HTTP / Unix Socket
- 权限控制
- Agent 调用日志
- 最近上下文聚合

---

## Phase 4：本地 AI，2-3 周

### 目标

增加真正有价值的本地 AI 动作。

### 功能

- Ollama 集成
- 错误日志总结
- Prompt 优化
- 代码解释
- JSON 解释
- AI 结果另存为 ClipItem

---

## Phase 5：多设备同步，后续

### 目标

支持个人 Mac 和公司 Mac 的本地同步。

### 功能

- 局域网发现
- 手动配对
- 加密传输
- 冲突处理
- 仅同步 Pin / Snippet
- 可选同步全部历史

---

## 19. 成功指标

## 19.1 v0.1 成功指标

| 指标 | 目标 |
|---|---|
| 连续自用时间 | 至少 3 天 |
| 崩溃次数 | 0 次严重崩溃 |
| 面板唤起 | 体感 < 100ms |
| 搜索响应 | 1000 条内 < 200ms |
| 剪贴板记录成功率 | > 99% |
| CLI 可用性 | Agent 能成功读取 recent/get/search |

---

## 19.2 v0.3 成功指标

| 指标 | 目标 |
|---|---|
| Agent 调用成功率 | > 99% |
| 错误日志总结可用率 | 主观可用 > 80% |
| 本地 AI 响应 | 常见日志 5-15 秒内完成 |
| 用户保留 | 作者自己持续使用 2 周以上 |

---

## 20. 风险与应对

| 风险 | 影响 | 应对 |
|---|---|---|
| NSPasteboard 监听不稳定 | 丢记录 | changeCount 轮询 + 日志 + 重试 |
| 粘贴模拟在部分 App 失败 | 用户体验差 | 提供只写回剪贴板模式 |
| 数据库膨胀 | 性能下降 | 最大数量限制 + 清理策略 |
| 敏感内容误保存 | 隐私风险 | 默认排除 App + 敏感关键词跳过 |
| AI 速度慢 | 体验差 | AI 后置 + 异步处理 + 缓存 |
| MVP 范围膨胀 | 做不完 | v0.1 严格只做纯文本核心链路 |
| macOS 权限问题 | 功能受限 | 明确权限提示和降级策略 |
| Agent 接口泄露隐私 | 安全风险 | 默认只 CLI，本地 HTTP 默认关闭 |

---

## 21. 开放问题

| 问题 | 建议 |
|---|---|
| 名称是否确定为 ForgeClip？ | 可以先用 ForgeClip，后续再定品牌 |
| 是否开源？ | 建议先闭源自用，稳定后再考虑开源 |
| v0.1 是否支持图片？ | 不支持 |
| v0.1 是否支持富文本？ | 不支持 |
| v0.1 是否接 AI？ | 不接，只预留架构 |
| Agent 接口先 CLI 还是 HTTP？ | 先 CLI |
| 默认保存多少条？ | 1000 条 |
| 默认是否跳过敏感内容？ | 是 |
| 默认是否开机启动？ | 否，用户手动开启 |

---

## 22. v0.1 开发任务拆分

## 22.1 App 基础

- 创建 macOS SwiftUI 项目
- 添加 MenuBarExtra
- 添加设置窗口
- 添加全局快捷键
- 添加浮动历史面板

## 22.2 Clipboard

- 实现 ClipboardMonitor
- 轮询 NSPasteboard changeCount
- 读取纯文本
- 获取当前前台 App
- 排除指定 App

## 22.3 Storage

- 集成 GRDB.swift
- 创建 clips 表
- 创建 settings 表
- 创建 app_exclusions 表
- 实现 ClipRepository
- 实现 migration

## 22.4 Processing

- content hash
- 去重逻辑
- 内容类型粗识别
- 敏感关键词检测
- 最大长度检测

## 22.5 UI

- 历史列表
- 搜索框
- Pin 按钮
- 类型 Badge
- 来源 App 显示
- 键盘导航
- Enter 粘贴

## 22.6 CLI

- 创建 forgeclip CLI target
- recent 命令
- get 命令
- search 命令
- pin / unpin 命令
- JSON 输出

## 22.7 QA

- 复制文本测试
- 重复内容测试
- 搜索测试
- 粘贴测试
- 排除 App 测试
- 重启恢复测试
- CLI 测试

---

## 23. v0.1 验收清单

### 基础功能

- [ ] App 可以常驻菜单栏
- [ ] 可以监听文本剪贴板
- [ ] 可以保存历史
- [ ] 可以去重
- [ ] 可以搜索
- [ ] 可以 Pin
- [ ] 可以粘贴历史内容
- [ ] 可以配置排除 App
- [ ] 可以设置最大历史数量

### CLI

- [ ] `forgeclip recent --limit 10` 可用
- [ ] `forgeclip recent --json` 可用
- [ ] `forgeclip get <id>` 可用
- [ ] `forgeclip search <keyword>` 可用
- [ ] `forgeclip pin <id>` 可用

### 隐私

- [ ] 默认排除密码管理器
- [ ] 敏感关键词默认跳过
- [ ] 用户可以清空所有历史
- [ ] 用户可以删除单条历史

### 稳定性

- [ ] 重启后历史保留
- [ ] 睡眠唤醒后继续监听
- [ ] 连续复制 100 条不崩溃
- [ ] 1000 条历史搜索不卡顿

---

## 24. 推荐 v0.1 项目目录结构

```text
ForgeClip/
  ForgeClipApp/
    App/
      ForgeClipApp.swift
      AppDelegate.swift
    UI/
      MenuBarView.swift
      ClipPanelView.swift
      ClipRowView.swift
      SettingsView.swift
    Services/
      ClipboardMonitor.swift
      ClipProcessor.swift
      PasteService.swift
      SearchService.swift
      SettingsService.swift
      ExclusionService.swift
    Storage/
      Database.swift
      ClipRepository.swift
      Migrations.swift
      Models/
        ClipItem.swift
        AppExclusion.swift
        Settings.swift
    Utilities/
      Hashing.swift
      AppDetector.swift
      SensitiveDetector.swift
  ForgeClipCLI/
    main.swift
    Commands/
      RecentCommand.swift
      GetCommand.swift
      SearchCommand.swift
      PinCommand.swift
  Package.swift
  README.md
```

---

## 25. 最终建议

ForgeClip 的长期方向可以很大，但 v0.1 必须非常小。

v0.1 的唯一目标是：

> 做出一个稳定、轻量、开发者友好的本地文本剪贴板工具，并让 CLI 可以读取最近上下文。

只要这个基础打稳，后面的 AI、Agent、同步、Snippet 都可以自然叠上去。

不建议一开始就做 AI、图片、富文本、局域网同步。那些功能都很有价值，但它们不是第一阶段验证产品价值的必要条件。

**推荐开工顺序：**

1. NSPasteboard 监听 Demo
2. SQLite 存储和去重
3. 快捷键唤起历史面板
4. 搜索和粘贴
5. Pin 和排除 App
6. CLI recent/get/search
7. 自用 3 天，记录问题
8. 再决定 v0.2 做 JSON / Stack Paste / Snippet

