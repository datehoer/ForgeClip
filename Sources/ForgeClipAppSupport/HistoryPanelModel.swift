import Foundation

@MainActor
public final class HistoryPanelModel: ObservableObject {
    @Published public private(set) var isPresented: Bool = false
    @Published public private(set) var searchFocusRequestID: Int = 0

    private let refreshHistory: () -> Void

    public init(refreshHistory: @escaping () -> Void) {
        self.refreshHistory = refreshHistory
    }

    public func show() {
        refreshHistory()
        searchFocusRequestID += 1
        isPresented = true
    }

    public func hide() {
        isPresented = false
    }

    public func toggle() {
        if isPresented {
            hide()
        } else {
            show()
        }
    }
}
