import SwiftUI

@main
struct ForgeClipMenuBarApp: App {
    @StateObject private var model = ForgeClipAppModel()

    var body: some Scene {
        MenuBarExtra("ForgeClip", systemImage: "doc.on.clipboard") {
            MenuBarContentView(model: model)
        }
        .menuBarExtraStyle(.window)

        Settings {
            if let settingsEditor = model.settingsEditorModel {
                SettingsView(model: settingsEditor)
            } else {
                Text("Settings unavailable")
                    .padding(20)
                    .frame(width: 320)
            }
        }
    }
}
