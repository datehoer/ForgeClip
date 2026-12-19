# ForgeClip

ForgeClip is a local-first macOS clipboard context center for developer workflows.

## Design System

The supplied design system is stored at [designs/ForgeClip-Design-System](designs/ForgeClip-Design-System/README.md), with its original archive at `designs/ForgeClip-Design-System.zip`. The original SwiftUI theme uses the bundled tokens. The compact menu uses the ForgeClip 2.0 Menu Bar Lab palette and bundled SVGs. The minimal menu is 248 × 252 pt. Standard mode is 282 pt wide and adapts to the chosen number of recent items. Components for features beyond the current MVP remain design references.

## Feature Designs

- [SSH image smart paste for Termius](docs/superpowers/specs/2026-09-26-ssh-image-smart-paste-design.md) (design only; not implemented)

## Local App Bundle

Build the signed local app bundle (native architecture, Release by default):

```bash
scripts/build-app-bundle.sh
```

The default output is:

```text
.build/app/ForgeClip.app
```

Run it from Finder or Terminal:

```bash
open .build/app/ForgeClip.app
```

Install without launching the app or interrupting a running copy. The installer updates an existing Applications copy, preferring /Applications when writable for new installs. Quit the old version and open the installed copy to switch versions.

```bash
./script/build_and_run.sh --install
```

Useful overrides:

```bash
CONFIGURATION=release scripts/build-app-bundle.sh
CONFIGURATION=debug scripts/build-app-bundle.sh
OUTPUT_DIR=.local/package-test scripts/build-app-bundle.sh
```

Local builds use the Apple Development identity in your login keychain. If multiple identities are available, set `FORGECLIP_SIGNING_IDENTITY` to the desired certificate fingerprint from `security find-identity -v -p codesigning`. The first successful signature saves the designated requirement under `.local/signing`. Updates must satisfy that requirement. A missing or incompatible identity stops packaging before replacing the previous build. This local development build is not notarized for public distribution.

For consistent screen capture permissions, keep using the installed app with the same bundle ID and signing identity. Moving from an ad hoc build may require a one-time grant. macOS may independently ask for confirmation again.

### 从本机自动发布

在维护者的 Apple Silicon Mac 上，运行一次 `scripts/install-publisher.sh` 安装仓库级 Git 钩子。需要 Xcode、已登录且可写入此仓库的 GitHub CLI，以及本机已验证的开发签名。私钥保留在钥匙串。安装脚本会保留已有的非 ForgeClip 钩子。

- 本机通过 Git 成功推送 `main` 后，发布脚本会核对推送记录和 GitHub 分支头。拉取、其他分支和单纯修改文档或测试不会发布。仅从其他设备或网页合并的变更不会触发本机签名。
- 自动发布和手动重试都使用 `/Applications/Xcode.app`。每次构建前会重新查找该 Xcode 的 macOS SDK，测试和打包共用同一套工具，不会更改系统的 `xcode-select` 设置。可运行 `/usr/bin/python3 -B scripts/test_publish.py` 检查 SDK 选择，检查过程不会创建发布。
- 发布脚本在临时目录中从该提交构建，运行测试并验证压缩包内的签名。应用代码或打包资源更新时自动递增补丁版本。需要指定更高版本时修改 `Packaging/VERSION`。可在 `docs/releases/<版本号>.md` 中提供更新说明。
- 发布的稳定版包含 Apple Silicon 安装包和 SHA256 校验文件。发布失败会重试两次。日志在 `.local/release-publisher/publish.log`，可运行 `/usr/bin/python3 scripts/publish.py "$PWD"` 重新检查。已发布的版本不会覆盖。
- 发布器副本保存在本仓库的 `.git/hooks`。修改发布器后重新运行安装脚本。要禁用自动发布，可移走该安装脚本创建的 `reference-transaction` 钩子。

### 自动更新

默认情况下，安装在「应用程序」中的 ForgeClip 启动后会检查 [GitHub Releases](https://github.com/datehoer/ForgeClip/releases)，随后每 6 小时检查一次。只请求公开的发布信息和安装包，不发送剪贴板、截图或历史记录。网络失败时 1 小时后重试。退出应用后没有常驻更新服务。可在「设置 → 通用」关闭自动检查和安装更新。

- 正式版本使用三段数字，例如 `v0.2.6`，附件命名为 `ForgeClip-0.2.6-arm64.zip`。压缩包顶层为 `ForgeClip.app`。草稿、预发布、其他架构和旧版本会跳过。
- 本地开发可在仓库执行 `mkdir -p .local && touch .local/automatic-updates`。之后通过 `scripts/build-app-bundle.sh` 构建默认 Release 版本时，会将签名包送入本机更新目录。移除这个标记即可停止本地投递。指定自定义输出目录的构建默认不投递。每次发布都要提高版本号。
- 应用每分钟检查本机专用更新目录 `~/Library/Application Support/ForgeClip/Updates`，验证签名、应用标识与版本。暂停监听、正在截图或保存、仍有贴图、菜单、历史面板或设置窗口时会延后。空闲时原子替换并在后台重新启动。启动请求失败时换回原版本。已安装的旧包会自动从更新目录移除。


## 菜单栏模式

在「设置 → 菜单栏」选择模式、图标和左键动作。暂停监听时会显示暂停标记。现有用户保留原模式。右键或按住 Control 点按图标始终打开菜单。

- **极简（默认）**　左键默认直接截图。工具菜单不读取或展示最近复制的内容。
- **标准**　左键默认打开菜单。可直接截图、录屏、贴图、打开历史或设置。最近复制默认显示 3 条，可选 0–5 条，设为 0 时不加载预览。
- **隐藏**　不显示常驻图标。用历史快捷键打开面板，再通过齿轮进入设置。未设置历史快捷键时无法隐藏，清除该快捷键会自动恢复图标。

左键还可单独指定为打开菜单、区域截图、选区录屏或打开历史。选「跟随模式」恢复模式默认行为。全局快捷键集中在「设置 → 快捷键」，可以修改、清除或恢复默认。默认 ⌘⌥⇧A 截图、⌘⇧V 打开历史，录屏快捷键默认未绑定。

「设置 → 通用」可暂停监听、更改历史数量与文本长度限制、控制是否显示来源应用，以及设置点按菜单记录或在历史中按回车时自动粘贴还是只复制。隐藏来源只影响显示。置顶记录不占用未置顶记录上限。下次写入时才清理超额记录。「隐私与安全」可选择应用或输入 Bundle ID 添加排除规则。

## 截图、录屏与贴图

极简模式点按菜单栏图标，或按 ⌘⌥⇧A。缺少录屏权限时，屏幕底部会显示引导。点「打开系统设置」后，打开 ForgeClip 的开关。若列表里没有它，可将引导条里的 ForgeClip.app 拖到列表，或点「＋」添加。按系统提示退出并重新打开应用，再次发起截图。拖动框选，点按高亮窗口选择可见区域，F 选整屏，D 恢复上次选区。回车复制，⌘S 保存，⇧⌘S 同时保存与复制，T 贴到桌面，Esc 取消。可在「设置 → 截图与贴图」配置双击动作、是否将截图加入历史、保存格式和目录。

**录屏**　点菜单中的「录屏」或使用选区录屏快捷键，框选后即可选择声音。也可以按 ⌘⌥⇧A 框选区域、点选窗口或按 F 选整屏，再按 R 或点工具栏的摄像机。分别选择「系统声音」和「麦克风」，再点「开始录制」。红框内录制实时画面和鼠标。录制范围固定，移动窗口时不会跟随。切换桌面、屏幕休眠或显示配置变化会结束录制。默认停止后选择 MP4、MOV 或循环 GIF，也可点垃圾桶并确认丢弃。在「设置 → 录屏」可以指定自动导出格式与独立目录，默认跟随截图目录。选择自动导出 GIF 且视频含音轨时会再次询问。可设置是否录制鼠标、视频最高帧率（15、30、60 帧/秒，默认 30）及 GIF 最长边（640、960、1280 像素，默认 960）。实际帧率取决于设备和画面变化。GIF 最高 10 帧/秒，长录屏会降低帧率。

两个声音来源默认关闭，可在「设置 → 录屏」更改默认值。录制中可点扬声器或麦克风分别开关，紫色表示开启。点「暂停」会停住计时、画面和声音，点「继续」后接着录。暂停时也能调整声音或直接结束，导出文件跳过暂停时段。录制前和录制中的选择只影响本次。系统声音包括选区外应用的声音。启用麦克风后，首次录制会请求权限。MP4 和 MOV 会混合所选声音，GIF 始终无声。使用扬声器时麦克风可能再次收到电脑声音，建议戴耳机。

在「截图与贴图」中可关闭截图音效，在「录屏」中可关闭录屏开始、结束提示音。两类提示音默认开启。截图成功复制、保存或贴到桌面时响一次，取消时不响。

录屏不会写入剪贴板或历史，历史排除规则不会遮挡实时画面。请先移走选区内的隐私内容。截图标注不会应用到视频，有标注时需先按 Q 清空。独立窗口截图和贴图编辑不提供录屏。导出失败可重试，请在退出 ForgeClip 前保存录屏。

贴图不激活应用。滚轮或捏合缩放，按住 ⌥ 滚动调透明度，双击关闭，右键重新标注、复制或保存。⌘⇧V 打开历史，选择图片后点击「贴到桌面」。贴图窗口和历史置顶是两项独立操作。

按下区域截图快捷键时，ForgeClip 用 ScreenCaptureKit 冻结鼠标所在屏幕。青色描边和白色四角提示鼠标下的窗口。框选、点选窗口、微调和切换整屏时共用这一帧。底图仅在内存中使用，只输出最终选区，边框和工具栏不会写入图片。独立的「光标下的窗口」快捷键仍可直接抓取窗口。ForgeClip 的设置窗口可以框选、点选或随整屏一起截取。菜单、历史面板、桌面贴图和标注工具栏仍会隐藏。跨屏选区不在本版范围。默认保存位置为 ~/Pictures/ForgeClip。历史沿用 20,000,000 字节上限和来源排除规则。暂停监听不会阻止主动复制或保存。图片内容没有自动敏感检测，分享前请用实心遮盖并核对导出结果。

开发时用完整 Xcode 工具链。打包脚本用 Python 3 生成临时编译器资源映射，使应用可以离开源码目录运行。以下可选测试使用合成图片，在桌面短暂显示测试窗口或贴图。

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
FORGECLIP_VERIFY_UI=1 FORGECLIP_VERIFY_MENU=1 swift test --no-parallel
FORGECLIP_BENCH=1 swift test -c release --filter CapturePerformanceTests
```

## 历史记录与隐私

- 启动或恢复监听时只记下当前剪贴板版本。暂停期间复制的内容不会补录。历史面板的「仅复制」沿用粘贴次数统计，不增加复制次数，也不改变原始来源。
- 排除规则优先采用设置中的 Bundle ID。来源没有 ID 时，才使用内置的敏感应用名称。带有保密或临时标记的内容仍会跳过。轮询无法保证捕获两次检查之间的每次复制，也无法始终确定写入应用。
- 截图按最终选区检查历史权限。选区与排除窗口相交、来源无法判断或监听已暂停时，仍可主动复制、保存或贴到桌面。窗口矩形无法准确判断遮挡，部分被其他窗口盖住的区域也可能跳过历史。
- `forgeclip clear` 清除全部未置顶历史。按时间清理时，`--older-than` 接受正整数加 `d`、`h` 或 `m`。只有明确提供 `--include-pinned` 才会清除符合条件的置顶记录。需要搜索以连字符开头的内容时，在搜索词前使用 `--`。
- 删除图片历史会清理托管目录中的对应文件。若文件暂时无法删除，后续写入或重新打开存储时会重试。主动另存的截图独立保留。
