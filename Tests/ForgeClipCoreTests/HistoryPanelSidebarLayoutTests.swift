import ForgeClipAppSupport
import Testing

struct HistoryPanelSidebarLayoutTests {
    @Test func filterRowsUseFullSidebarContentWidthAsHitTarget() {
        #expect(HistoryPanelSidebarLayout.sidebarWidth == 210)
        #expect(HistoryPanelSidebarLayout.contentHorizontalPadding == 10)
        #expect(HistoryPanelSidebarLayout.filterRowHeight == 40)
        #expect(HistoryPanelSidebarLayout.filterCornerRadius == 9)
        #expect(HistoryPanelSidebarLayout.filterHitTargetWidth == 190)
    }
}
