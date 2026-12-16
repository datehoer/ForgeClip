import Foundation

enum RelativeTimeLabel {
    static func text(for date: Date, now: Date = Date()) -> String {
        let elapsed = max(0, Int(now.timeIntervalSince(date)))
        switch elapsed {
        case ..<60:
            return "刚刚"
        case ..<3_600:
            return "\(elapsed / 60) 分钟前"
        case ..<86_400:
            return "\(elapsed / 3_600) 小时前"
        case ..<2_592_000:
            return "\(elapsed / 86_400) 天前"
        case ..<31_536_000:
            return "\(elapsed / 2_592_000) 个月前"
        default:
            return "\(elapsed / 31_536_000) 年前"
        }
    }
}
