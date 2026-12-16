# ForgeClip

ForgeClip is a local-first macOS clipboard context center for developer workflows.

## Design System

The supplied design system is stored at [designs/ForgeClip-Design-System](designs/ForgeClip-Design-System/README.md), with its original archive at `designs/ForgeClip-Design-System.zip`. Native colors and dimensions in `ForgeClipStyle.swift` follow `tokens.json`; the packaged App and menu bar icons use the supplied assets. Components for features beyond the current MVP remain design references.

## Feature Designs

- [SSH image smart paste for Termius](docs/superpowers/specs/2026-09-26-ssh-image-smart-paste-design.md) (design only; not implemented)

## Local App Bundle

Build the unsigned local app bundle (native architecture, Release by default):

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

Install it into the user Applications folder so Launchpad can discover it:

```bash
./script/build_and_run.sh --install
```

Useful overrides:

```bash
CONFIGURATION=release scripts/build-app-bundle.sh
CONFIGURATION=debug scripts/build-app-bundle.sh
OUTPUT_DIR=.local/package-test scripts/build-app-bundle.sh
```

The bundle is intended for local development and validation. It is not signed, notarized, or packaged for distribution.

## 截图与贴图

在菜单栏点击「截图」，或按 ⌘⌥⇧A。首次截图需要用户在 macOS 授予屏幕录制权限。拖动框选，点按独立窗口，F 选当前屏幕，D 恢复上次选区。回车复制，⌘S 保存，⇧⌘S 同时保存与复制，T 贴到桌面，Esc 取消。可在「设置 → 截图」自定义全局键、双击动作、保存格式和目录。

贴图不激活应用。滚轮或捏合缩放，按住 ⌥ 滚动调透明度，双击关闭，右键重新标注、复制或保存。⌘⇧V 打开历史，选择图片后点击「贴到桌面」。贴图窗口和历史置顶是两项独立操作。

区域截图先在实时桌面框选，松手后通过 ScreenCaptureKit 的 sourceRect 请求选区像素，保留框内画面用于标注。移动选区或调整大小后按新范围取图。窗口模式直接抓窗口，F 才请求全屏。截图默认排除本应用。当前屏幕按指针位置选择。跨屏选区不在本版范围。默认保存位置为 ~/Pictures/ForgeClip。历史沿用 20,000,000 字节上限和来源排除规则。暂停监听不会阻止主动复制或保存。图片内容没有自动敏感检测，分享前请用实心遮盖并核对导出结果。

开发时用完整 Xcode 工具链。打包脚本用 Python 3 生成临时编译器资源映射，使应用可以离开源码目录运行。以下可选测试使用合成图片，在桌面短暂显示测试窗口或贴图。

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
FORGECLIP_VERIFY_UI=1 FORGECLIP_VERIFY_MENU=1 swift test --no-parallel
FORGECLIP_BENCH=1 swift test -c release --filter CapturePerformanceTests
```
