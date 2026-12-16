import SwiftUI

/// ForgeClip design tokens. Colors live in ForgeClipColors.xcassets (light + dark).
extension Color {
    enum FC {
        static let window = Color("window")
        static let sidebar = Color("sidebar")
        static let surface = Color("surface")
        static let surfaceRaised = Color("surface-raised")
        static let fillHover = Color("fill-hover")
        static let fillControl = Color("fill-control")
        static let fillTrack = Color("fill-track")
        static let separator = Color("separator")
        static let borderControl = Color("border-control")
        static let ink = Color("ink")
        static let inkSecondary = Color("ink-secondary")
        static let inkDisabled = Color("ink-disabled")
        static let accent = Color("accent")
        static let accentHover = Color("accent-hover")
        static let onAccent = Color("on-accent")
        static let accentSoft = Color("accent-soft")
        static let accentText = Color("accent-text")
        static let focusRing = Color("focus-ring")
        static let selectionInactive = Color("selection-inactive")
        static let success = Color("success")
        static let warning = Color("warning")
        static let danger = Color("danger")
        static let onDanger = Color("on-danger")
        static let kindText = Color("kind-text")
        static let kindCode = Color("kind-code")
        static let kindJson = Color("kind-json")
        static let kindLink = Color("kind-link")
        static let kindShell = Color("kind-shell")
        static let kindLog = Color("kind-log")
        static let kindPrompt = Color("kind-prompt")
        static let kindImage = Color("kind-image")
        static let kindRich = Color("kind-rich")
        static let scrim = Color("scrim")
        static let hud = Color("hud")
        static let hudInk = Color("hud-ink")
        static let brandTeal = Color("brand-teal")
        static let brandTealBright = Color("brand-teal-bright")
        static let brandSlate = Color("brand-slate")
        static let brandSlateMid = Color("brand-slate-mid")
        static let brandPaper = Color("brand-paper")
        static let progressTrack = Color("progress-track")
    }
}

enum FCSpacing {
    static let space1: CGFloat = 4
    static let space2: CGFloat = 8
    static let space3: CGFloat = 12
    static let space4: CGFloat = 16
    static let space5: CGFloat = 20
    static let space6: CGFloat = 24
    static let space8: CGFloat = 32
}

enum FCRadius {
    static let radiusXs: CGFloat = 4
    static let radiusSm: CGFloat = 6
    static let radiusMd: CGFloat = 8
    static let radiusLg: CGFloat = 12
    static let radiusFull: CGFloat = 999
}

enum FCSize {
    static let controlSm: CGFloat = 22
    static let controlMd: CGFloat = 28
    static let rowSidebar: CGFloat = 28
    static let rowClip: CGFloat = 52
    static let iconSm: CGFloat = 16
    static let iconMd: CGFloat = 28
    static let sidebarWidth: CGFloat = 176
    static let panelWidth: CGFloat = 760
    static let panelHeight: CGFloat = 480
    static let menubarWidth: CGFloat = 360
    static let settingsWidth: CGFloat = 640
    static let menuWidth: CGFloat = 232
}
