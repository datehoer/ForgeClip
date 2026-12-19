import AppKit
import SwiftUI

enum MenuLayout {
    static func size(for mode: MenuBarMode, unavailable: Bool = false, recentCount: Int = 3) -> CGSize {
        if unavailable { return CGSize(width: 248, height: 138) }
        if mode == .minimal { return CGSize(width: 248, height: 252) }
        let recent = recentCount > 0 ? 28 + min(5, recentCount) * 34 : 0
        return CGSize(width: 282, height: 116 + recent)
    }
}

// Obsidian Forge / Studio Paper from the approved Menu Bar Lab frames.
enum MenuPalette {
    static let window = ForgeClipStyle.adaptiveColor(light: 0xF7F8FA, dark: 0x0F1116)
    static let primary = ForgeClipStyle.adaptiveColor(light: 0x11141C, dark: 0xF4F6FB)
    static let secondary = ForgeClipStyle.adaptiveColor(light: 0x4B5368, dark: 0xA6AFC4)
    static let accent = ForgeClipStyle.adaptiveColor(light: 0x4F46E5, dark: 0x6366F1)
    static let bright = ForgeClipStyle.adaptiveColor(light: 0x6366F1, dark: 0x818CF8)
    static let control = ForgeClipStyle.adaptiveColor(light: 0xFFFFFF, dark: 0x222736)
    static let running = ForgeClipStyle.adaptiveColor(light: 0x059669, dark: 0x34D399)
    static let border = ForgeClipStyle.adaptiveColor(light: 0, dark: 0xFFFFFF, lightAlpha: 0.10, darkAlpha: 0.10)
    static let hover = ForgeClipStyle.adaptiveColor(light: 0, dark: 0xFFFFFF, lightAlpha: 0.06, darkAlpha: 0.06)
}

enum MenuGlyph: String, CaseIterable {
    case brand, capture, previous, pin, history, settings, quit, code, shell, image
    case activeLight = "active-light"
    case activeDark = "active-dark"

    @MainActor private static let icons: [MenuGlyph: NSImage] = {
        var result: [MenuGlyph: NSImage] = [:]
        for glyph in allCases {
            if let url = Bundle.module.url(
                forResource: glyph.rawValue, withExtension: "svg", subdirectory: "MenuAssets"),
                let image = NSImage(contentsOf: url)
            {
                result[glyph] = image
            }
        }
        return result
    }()

    @MainActor var icon: NSImage? { Self.icons[self] }

    @MainActor var view: some View {
        Group {
            if let icon { Image(nsImage: icon).renderingMode(.original).fixedSize() }
        }.accessibilityHidden(true)
    }
}
