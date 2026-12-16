import ForgeClipAppSupport
import Testing

struct HistoryPanelSidebarLayoutTests {
    @Test func filterRowsUseFullSidebarContentWidthAsHitTarget() {
        #expect(HistoryPanelSidebarLayout.sidebarWidth == 176)
        #expect(HistoryPanelSidebarLayout.contentHorizontalPadding == 8)
        #expect(HistoryPanelSidebarLayout.filterRowHeight == 28)
        #expect(HistoryPanelSidebarLayout.filterCornerRadius == 6)
        #expect(HistoryPanelSidebarLayout.filterHitTargetWidth == 160)
    }
}
