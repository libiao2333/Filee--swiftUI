#if os(iOS)
import SwiftUI
import FileeKit

/// iOS root: Convert / History / Settings tabs.
struct RootiOSView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let palette = BrandPalette(hex: model.settings.accentHex)
        TabView {
            HomeiOSView()
                .tabItem {
                    Label(String(localized: "tab.convert"), systemImage: "wand.and.stars")
                }
            HistoryView()
                .tabItem {
                    Label(String(localized: "tab.history"), systemImage: "clock.arrow.circlepath")
                }
            SettingsiOSView()
                .tabItem {
                    Label(String(localized: "tab.settings"), systemImage: "gearshape")
                }
        }
        .tint(palette.base)
        .toastOverlay(model.toast)
    }
}
#endif
