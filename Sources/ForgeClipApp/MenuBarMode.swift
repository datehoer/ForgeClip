import Foundation

enum MenuBarMode: String, CaseIterable, Identifiable {
    case minimal, standard, hidden

    static let defaultsKey = "forgeclip.menu.mode"
    static let legacyKey = "forgeclip.menu.visible"
    var id: Self { self }

    var title: String {
        switch self {
        case .minimal: "极简"
        case .standard: "标准"
        case .hidden: "隐藏"
        }
    }

    enum Action { case capture, menu, none }

    func action(secondary: Bool) -> Action {
        switch self {
        case .minimal: secondary ? .menu : .capture
        case .standard: .menu
        case .hidden: .none
        }
    }

    // Keep a legacy opt-out. A hidden icon needs a working route back to Settings.
    static func resolve(in defaults: UserDefaults, hasHistoryShortcut: Bool) -> Self {
        let saved = defaults.string(forKey: defaultsKey)
        let previousHidden = saved == nil && defaults.object(forKey: legacyKey) as? Bool == false
        var mode = saved.flatMap(Self.init(rawValue:)) ?? (previousHidden ? .hidden : .minimal)
        if mode == .hidden && !hasHistoryShortcut { mode = .minimal }
        if saved != mode.rawValue { defaults.set(mode.rawValue, forKey: defaultsKey) }
        return mode
    }
}
