import ForgeClipAppSupport
import SwiftUI

enum ForgeClipStyle {
    static let primary = Color(red: 0.0, green: 0.35, blue: 0.74)
    static let primaryBright = Color(red: 0.0, green: 0.44, blue: 0.92)
    static let surface = Color(nsColor: .windowBackgroundColor)
    static let surfaceLow = Color(nsColor: .controlBackgroundColor)
    static let surfaceHigh = Color(nsColor: .textBackgroundColor)
    static let outline = Color(nsColor: .separatorColor)
    static let pinned = Color(red: 0.82, green: 0.58, blue: 0.0)
    static let success = Color(red: 0.0, green: 0.55, blue: 0.32)
    static let danger = Color(red: 0.73, green: 0.10, blue: 0.10)
}

struct ClipContentTypeVisual {
    var systemImage: String
    var tint: Color

    static func forItem(_ item: HistoryMenuItem) -> ClipContentTypeVisual {
        if item.isPinned {
            return .init(systemImage: "pin.fill", tint: ForgeClipStyle.pinned)
        }

        switch item.contentTypeLabel.lowercased() {
        case "code", "shell":
            return .init(systemImage: "terminal", tint: ForgeClipStyle.primary)
        case "url":
            return .init(systemImage: "link", tint: ForgeClipStyle.primaryBright)
        case "json":
            return .init(systemImage: "curlybraces", tint: ForgeClipStyle.primary)
        case "log":
            return .init(systemImage: "exclamationmark.triangle", tint: ForgeClipStyle.danger)
        case "prompt":
            return .init(systemImage: "text.bubble", tint: ForgeClipStyle.primary)
        case "image":
            return .init(systemImage: "photo", tint: ForgeClipStyle.success)
        default:
            return .init(systemImage: "text.alignleft", tint: .secondary)
        }
    }
}

struct ClipTypeBadge: View {
    var label: String
    var tint: Color
    var isSelected: Bool = false

    var body: some View {
        Text(label.uppercased())
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(isSelected ? Color.white : tint)
            .background((isSelected ? Color.white.opacity(0.18) : tint.opacity(0.12)), in: RoundedRectangle(cornerRadius: 4))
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
        .foregroundStyle(isDisabled ? Color.secondary.opacity(0.35) : tint)
        .background(Color.primary.opacity(0.001), in: RoundedRectangle(cornerRadius: 6))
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
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)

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
                .help("Clear Search")
            } else if showsShortcutHint {
                HStack(spacing: 2) {
                    Text("⌘")
                    Text("F")
                }
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(ForgeClipStyle.surfaceLow, in: RoundedRectangle(cornerRadius: 5))
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 36)
        .background(ForgeClipStyle.surfaceHigh.opacity(0.82), in: RoundedRectangle(cornerRadius: 9))
        .overlay {
            RoundedRectangle(cornerRadius: 9)
                .stroke(ForgeClipStyle.outline.opacity(isFocused.wrappedValue ? 0.50 : 0.38), lineWidth: 1)
        }
    }
}
