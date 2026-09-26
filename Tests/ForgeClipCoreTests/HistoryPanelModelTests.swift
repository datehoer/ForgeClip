import ForgeClipAppSupport
import Testing

@MainActor
struct HistoryPanelModelTests {
    @Test func shortcutHintsExposeGlobalHistoryShortcut() {
        #expect(HistoryShortcutHints.showHistoryPanel == "⌘⇧V")
    }

    @Test func listFooterShowsWhenHistoryCanLoadMore() {
        #expect(HistoryPanelListFooter.shouldShow(canLoadMore: true))
        #expect(!HistoryPanelListFooter.shouldShow(canLoadMore: false))
    }

    @Test func showRefreshesHistoryAndRequestsSearchFocus() {
        var refreshCount = 0
        let model = HistoryPanelModel {
            refreshCount += 1
        }

        model.show()

        #expect(model.isPresented)
        #expect(model.searchFocusRequestID == 1)
        #expect(refreshCount == 1)
    }

    @Test func showWhilePresentedRefreshesAndRequestsFocusAgain() {
        var refreshCount = 0
        let model = HistoryPanelModel {
            refreshCount += 1
        }

        model.show()
        model.show()

        #expect(model.isPresented)
        #expect(model.searchFocusRequestID == 2)
        #expect(refreshCount == 2)
    }

    @Test func toggleShowsThenHidesWithoutRefreshingOnHide() {
        var refreshCount = 0
        let model = HistoryPanelModel {
            refreshCount += 1
        }

        model.toggle()
        model.toggle()

        #expect(!model.isPresented)
        #expect(model.searchFocusRequestID == 1)
        #expect(refreshCount == 1)
    }

    @Test func hideClearsPresentedState() {
        let model = HistoryPanelModel {}

        model.show()
        model.hide()

        #expect(!model.isPresented)
    }
}
