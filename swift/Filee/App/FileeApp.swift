import SwiftUI
import FileeKit

@main
struct FileeApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        #if os(macOS)
        Window("Filee", id: "main") {
            RootMacView()
                .environment(model)
                .preferredColorScheme(model.settings.appearance.colorScheme)
                .onChange(of: model.settings) { _, _ in
                    model.persistSettings()
                }
        }
        .defaultSize(width: 1100, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }

        MenuBarExtra("Filee", systemImage: "circle.hexagongrid.fill") {
            MenuBarContent()
                .environment(model)
        }
        .menuBarExtraStyle(.menu)
        #else
        WindowGroup {
            RootiOSView()
                .environment(model)
                .preferredColorScheme(model.settings.appearance.colorScheme)
                .onChange(of: model.settings) { _, _ in
                    model.persistSettings()
                }
        }
        #endif
    }
}
