import CoreGraphics

public enum HistoryPanelSidebarLayout {
    public static let sidebarWidth: CGFloat = 210
    public static let contentHorizontalPadding: CGFloat = 10
    public static let filterRowHeight: CGFloat = 40
    public static let filterCornerRadius: CGFloat = 9

    public static var filterHitTargetWidth: CGFloat {
        sidebarWidth - contentHorizontalPadding * 2
    }
}
