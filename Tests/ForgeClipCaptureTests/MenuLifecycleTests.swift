import AppKit
import ForgeClipCore
import Testing
@testable import ForgeClipApp

struct MenuLifecycleTests {
    // This test shows the real AppKit menu on a logged-in Mac. Keep it opt-in.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["FORGECLIP_VERIFY_MENU"] == "1"))
    @MainActor func menuReopensWithHistory() async throws {
        _ = NSApplication.shared
        let previousPolicy = NSApp.activationPolicy()
        NSApp.setActivationPolicy(.prohibited)
        defer { NSApp.setActivationPolicy(previousPolicy) }
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let path = folder.appending(path: "menu.sqlite").path
        let service = ClipService(store: try SQLiteClipStore(path: path), processor: ClipProcessor())
        for i in 0..<80 { try service.record(content: "ForgeClip test row \(i)") }
        let model = ForgeClipAppModel(environment: ["FORGECLIP_DATABASE_PATH": path], startBackgroundServices: false)
        let history = try #require(model.historyMenuModel)
        let menu = StatusMenuController(model: model)
        defer { menu.close(); menu.setVisible(false) }
        try await Task.sleep(for: .milliseconds(200))
        let process = ProcessInfo.processInfo.processIdentifier
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        var unchanged = 0
        for i in 0..<10 {
            menu.toggle()
            try await Task.sleep(for: .milliseconds(150))
            try #require(menu.isShown)
            #expect(history.totalItemCount == 80)
            let current = NSWorkspace.shared.frontmostApplication?.processIdentifier
            #expect(current != process)
            if current == front { unchanged += 1 }
            if i == 0 {
                let cpu = clock()
                try await Task.sleep(for: .seconds(2))
                let seconds = Double(clock() - cpu) / Double(CLOCKS_PER_SEC)
                print("Open menu, 2s CPU time: \(seconds)s")
                #expect(seconds < 1.0)
            }
            if i.isMultiple(of: 2) { menu.toggle() } else { model.dismissMenu?() }
            try await Task.sleep(for: .milliseconds(55))
            #expect(!menu.isShown)
        }
        model.toggleHistoryPanel()
        try await Task.sleep(for: .milliseconds(180))
        #expect(model.historyPanelModel?.isPresented == true)
        #expect(NSWorkspace.shared.frontmostApplication?.processIdentifier != process)
        model.toggleHistoryPanel()
        #expect(model.historyPanelModel?.isPresented == false)
        print("Same frontmost app in \(unchanged)/10 menu checks")
    }
}
