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

    enum Action { case capture, record, history, menu, none }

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

enum MenuPrimaryAction: String, CaseIterable {
    case automatic, menu, capture, record, history

    static let key = "forgeclip.menu.primary"
    var title: String {
        switch self {
        case .automatic: "跟随模式"
        case .menu: "打开菜单"
        case .capture: "区域截图"
        case .record: "选区录屏"
        case .history: "打开历史"
        }
    }
}

enum StatusIcon: String, CaseIterable {
    case clipboard, scissors, camera, stack = "square.on.square"

    static let key = "forgeclip.menu.icon"
    var title: String {
        switch self {
        case .clipboard: "剪贴板"
        case .scissors: "剪刀"
        case .camera: "相机"
        case .stack: "叠放"
        }
    }
}

struct MenuPreferences: Equatable {
    static let recentKey = "forgeclip.menu.recentCount"
    let icon: StatusIcon
    let primary: MenuPrimaryAction
    let recentCount: Int

    init(defaults: UserDefaults = .standard) {
        icon = defaults.string(forKey: StatusIcon.key).flatMap(StatusIcon.init(rawValue:)) ?? .clipboard
        primary = defaults.string(forKey: MenuPrimaryAction.key).flatMap(MenuPrimaryAction.init) ?? .automatic
        recentCount = min(5, max(0, defaults.object(forKey: Self.recentKey) as? Int ?? 3))
    }

    func click(in mode: MenuBarMode, secondary: Bool) -> MenuBarMode.Action {
        guard mode != .hidden, !secondary, primary != .automatic else { return mode.action(secondary: secondary) }
        switch primary {
        case .capture: return .capture
        case .record: return .record
        case .history: return .history
        case .menu, .automatic: return .menu
        }
    }
}
