import AppKit
import ForgeClipAppSupport
import SwiftUI

enum ForgeClipStyle {
    // Values mirror designs/ForgeClip-Design-System/tokens.json.
    static let window = adaptiveColor(light: 0xECECEC, dark: 0x2B2B2B)
    static let sidebar = adaptiveColor(light: 0xE3E3E6, dark: 0x252528)
    static let surface = adaptiveColor(light: 0xFFFFFF, dark: 0x1E1E1E)
    static let surfaceRaised = adaptiveColor(light: 0xF7F7F7, dark: 0x323234)
    static let fillHover = adaptiveColor(light: 0x000000, dark: 0xFFFFFF, lightAlpha: 0.05, darkAlpha: 0.07)
    static let fillControl = adaptiveColor(light: 0xFFFFFF, dark: 0x4A4A4E)
    static let fillTrack = adaptiveColor(light: 0xDCDCE0, dark: 0x3A3A3D)
    static let outline = adaptiveColor(light: 0x000000, dark: 0xFFFFFF, lightAlpha: 0.12, darkAlpha: 0.12)
    static let borderControl = adaptiveColor(light: 0x77777C, dark: 0x7C7C82)
    static let ink = adaptiveColor(light: 0x1D1D1F, dark: 0xF2F2F7)
    static let inkSecondary = adaptiveColor(light: 0x5E5E63, dark: 0xAEAEB2)
    static let inkDisabled = adaptiveColor(light: 0xA7A7AB, dark: 0x6A6A6E)
    static let primary = adaptiveColor(light: 0x0D7068, dark: 0x59DCCE)
    static let primaryBright = adaptiveColor(light: 0x0A5C55, dark: 0x80F1E3)
    static let onAccent = adaptiveColor(light: 0xFFFFFF, dark: 0x131F25)
    static let selection = adaptiveColor(light: 0xD3F2EE, dark: 0x173B39)
    static let selectionOutline = primary.opacity(0.35)
    static let accentText = adaptiveColor(light: 0x0A6259, dark: 0x6EE7D9)
    static let selectionInactive = fillTrack
    static let pinned = primary
    static let success = adaptiveColor(light: 0x1A6E2F, dark: 0x5FD27C)
    static let warning = adaptiveColor(light: 0x95560A, dark: 0xFFB54A)
    static let danger = adaptiveColor(light: 0xC0271F, dark: 0xFF7A70)
    static let kindText = adaptiveColor(light: 0x6E6E73, dark: 0xA1A1A6)
    static let kindCode = adaptiveColor(light: 0x2E62C9, dark: 0x7AA7FF)
    static let kindJSON = adaptiveColor(light: 0x8A5A00, dark: 0xE6B450)
    static let kindLink = adaptiveColor(light: 0xB4531A, dark: 0xFF9A5C)
    static let kindShell = adaptiveColor(light: 0x2F7D32, dark: 0x7BCB7F)
    static let kindLog = adaptiveColor(light: 0x5A6472, dark: 0x9AA5B4)
    static let kindPrompt = adaptiveColor(light: 0x7048C8, dark: 0xB49CFF)
    static let kindImage = adaptiveColor(light: 0xB03A7A, dark: 0xF28CC4)

    // Compatibility names for views that have not yet switched to semantic layers.
    static let surfaceLow = window
    static let surfaceHigh = surfaceRaised

    private static func adaptiveColor(light: UInt32, dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
        func native(_ hex: UInt32, alpha: CGFloat) -> NSColor {
            NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                    green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255,
                    alpha: alpha)
        }
        let lightColor = native(light, alpha: lightAlpha)
        let darkColor = native(dark, alpha: darkAlpha)
        return Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? darkColor : lightColor
        })
    }
}

enum ForgeClipMetrics {
    static let panelWidth: CGFloat = 760
    static let panelHeight: CGFloat = 480
    static let menuWidth: CGFloat = 340
    static let settingsWidth: CGFloat = 640
    static let sidebarWidth: CGFloat = 176
    static let previewWidth: CGFloat = 280
    static let rowHeight: CGFloat = 52
    static let controlHeight: CGFloat = 28
}

struct ClipContentTypeVisual {
    var systemImage: String
    var tint: Color

    static func forItem(_ item: HistoryMenuItem) -> ClipContentTypeVisual {
        if item.isPinned {
            return .init(systemImage: "pin.fill", tint: ForgeClipStyle.pinned)
        }

        switch item.contentTypeLabel.lowercased() {
        case "code":
            return .init(systemImage: "chevron.left.forwardslash.chevron.right", tint: ForgeClipStyle.kindCode)
        case "shell":
            return .init(systemImage: "terminal", tint: ForgeClipStyle.kindShell)
        case "url":
            return .init(systemImage: "link", tint: ForgeClipStyle.kindLink)
        case "json":
            return .init(systemImage: "curlybraces", tint: ForgeClipStyle.kindJSON)
        case "log":
            return .init(systemImage: "list.bullet.rectangle", tint: ForgeClipStyle.kindLog)
        case "prompt":
            return .init(systemImage: "text.bubble", tint: ForgeClipStyle.kindPrompt)
        case "image":
            return .init(systemImage: "photo", tint: ForgeClipStyle.kindImage)
        default:
            return .init(systemImage: "doc.plaintext", tint: ForgeClipStyle.kindText)
        }
    }
}

struct ClipTypeBadge: View {
    var label: String
    var tint: Color
    var isSelected: Bool = false

    var body: some View {
        Text(displayLabel)
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(tint)
            .background(isSelected ? ForgeClipStyle.onAccent.opacity(0.18) : ForgeClipStyle.surfaceRaised, in: RoundedRectangle(cornerRadius: 4))
    }

    private var displayLabel: String {
        switch label.lowercased() {
        case "code": return "代码"
        case "shell": return "命令"
        case "url": return "链接"
        case "json": return "JSON"
        case "log": return "日志"
        case "prompt": return "提示词"
        case "image": return "图片"
        default: return "文本"
        }
    }
}

struct ForgeIconButton: View {
    var title: String
    var systemImage: String
    var tint: Color = .secondary
    var isDisabled: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(isDisabled ? ForgeClipStyle.inkDisabled : tint)
        .background(ForgeClipStyle.fillHover.opacity(0.001), in: RoundedRectangle(cornerRadius: 6))
        .disabled(isDisabled)
        .help(title)
    }
}

struct ForgeSearchField: View {
    var placeholder: String
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding
    var showsShortcutHint: Bool = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(ForgeClipStyle.inkSecondary)

            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .focused(isFocused)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("清除搜索")
            } else if showsShortcutHint {
                HStack(spacing: 2) {
                    Text("⌘")
                    Text("F")
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(ForgeClipStyle.inkSecondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(ForgeClipStyle.fillControl, in: RoundedRectangle(cornerRadius: 4))
            }
        }
        .padding(.horizontal, 8)
        .frame(height: ForgeClipMetrics.controlHeight)
        .background(ForgeClipStyle.surface, in: RoundedRectangle(cornerRadius: 6))
        .overlay {
            RoundedRectangle(cornerRadius: 6)
                .stroke(ForgeClipStyle.borderControl, lineWidth: 1)
        }
        .overlay {
            if isFocused.wrappedValue {
                RoundedRectangle(cornerRadius: 7)
                    .stroke(ForgeClipStyle.primary, lineWidth: 2)
                    .padding(-2)
            }
        }
    }
}
