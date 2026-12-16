import Foundation
@preconcurrency import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let showHistoryPanel = Self(
        "showHistoryPanel",
        default: .init(.v, modifiers: [.command, .shift])
    )
}

extension Notification.Name {
    static let forgeClipShortcutChanged = Notification.Name("ForgeClip.shortcutChanged")
}
