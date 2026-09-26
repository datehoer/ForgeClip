import CoreGraphics
import ForgeClipAppSupport
import Testing

struct HistoryPanelPlacementTests {
    @Test func centeredFrameUsesProvidedVisibleFrame() {
        let frame = HistoryPanelPlacement.centeredFrame(
            windowSize: CGSize(width: 980, height: 640),
            visibleFrame: CGRect(x: 100, y: 50, width: 1440, height: 860)
        )

        #expect(frame == CGRect(x: 330, y: 160, width: 980, height: 640))
    }

    @Test func visibleFrameContainingMouseLocationPrefersMatchingScreen() {
        let first = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let second = CGRect(x: 1440, y: 0, width: 1920, height: 1080)

        let frame = HistoryPanelPlacement.visibleFrame(
            containing: CGPoint(x: 2200, y: 500),
            screens: [first, second],
            fallback: first
        )

        #expect(frame == second)
    }

    @Test func visibleFrameFallsBackWhenMouseIsOutsideKnownScreens() {
        let first = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let fallback = CGRect(x: -1280, y: 0, width: 1280, height: 800)

        let frame = HistoryPanelPlacement.visibleFrame(
            containing: CGPoint(x: 5000, y: 5000),
            screens: [first],
            fallback: fallback
        )

        #expect(frame == fallback)
    }
}
