import CoreGraphics

public enum HistoryPanelSidebarLayout {
    public static let sidebarWidth: CGFloat = 176
    public static let contentHorizontalPadding: CGFloat = 8
    public static let filterRowHeight: CGFloat = 28
    public static let filterCornerRadius: CGFloat = 6

    public static var filterHitTargetWidth: CGFloat {
        sidebarWidth - contentHorizontalPadding * 2
    }
}
