import CoreGraphics

public enum HistoryPanelPlacement {
    public static func centeredFrame(windowSize: CGSize, visibleFrame: CGRect) -> CGRect {
        CGRect(
            x: visibleFrame.midX - windowSize.width / 2,
            y: visibleFrame.midY - windowSize.height / 2,
            width: windowSize.width,
            height: windowSize.height
        )
    }

    public static func visibleFrame(
        containing point: CGPoint,
        screens: [CGRect],
        fallback: CGRect?
    ) -> CGRect? {
        screens.first { $0.contains(point) } ?? fallback ?? screens.first
    }
}
