import Foundation
import ForgeClipCore
import ForgeClipAppSupport
import Testing

@MainActor
struct HistoryPerformanceTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["FORGECLIP_BENCH"] == "1"))
    func menuAndHistoryOnLongClips() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let db = dir.appendingPathComponent("bench.sqlite").path
        let storage = try SQLiteClipStore(path: db)
        let body = String(repeating: "Example text 你好  ", count: 1000)
        for i in 0..<1000 {
            let time = Date(timeIntervalSince1970: Double(i))
            try storage.save(ClipItem(id: String(i), content: "\(i) " + body, contentHash: "test-\(i)",
                                      contentType: .text, createdAt: time, updatedAt: time, lastCopiedAt: time))
        }
        let services = try ForgeClipAppBootstrap.makeAppServices(databasePath: db,
            settingsPath: dir.appendingPathComponent("test.json").path)
        let history = services.historyMenuModel
        func measure(_ title: String, _ body: () -> Void) {
            body()
            let samples = (0..<11).map { _ in
                let start = DispatchTime.now().uptimeNanoseconds
                body()
                return Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
            }
            print("History benchmark \(title) median ms", samples.sorted()[5])
        }
        measure("quick") { history.refreshQuickItems() }
        measure("first page") { history.refresh() }
        measure("search") { history.updateQuery("Example") }
        #expect(history.quickItems.count == 3 && history.items.count == 50 && history.totalItemCount == 1000)
    }
}
