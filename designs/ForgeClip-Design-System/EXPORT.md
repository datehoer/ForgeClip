# ForgeClip Design System — 导出包

- `README.md` — 品牌说明书（设计规则、文案、色彩、字体、图标）
- `tokens.json` — 全部设计令牌（源数据）
- `tokens.css` — 令牌的 CSS 变量版（浅色/深色，含 prefers-color-scheme）
- `xcode/ForgeClipColors.xcassets` — 拖进 Xcode 即可用的颜色资源，每个颜色自带浅色/深色两套值
- `xcode/ForgeClipTokens.swift` — `Color.FC.accent`、`FCSpacing.space4`、`FCRadius.radiusLg` 等 SwiftUI 常量
- `assets/` — App 图标、菜单栏模板图标
- `components/<名称>/README.md` — 每个组件的用法规则；`preview.html` 是网页预览片段
- `components/bundle.js`、`bundle.css`、`index.d.ts` — 网页版组件实现（React 18），用于原型和预览，不是 App 代码
