#if os(macOS)
import SwiftUI
import AppKit
import FileeKit

/// macOS main window: standard sidebar (Liquid Glass on macOS 26+) + selected page.
struct RootMacView: View {
    @Environment(AppModel.self) private var model
    @State private var page: SidebarPage? = .home

    var body: some View {
        let palette = BrandPalette(hex: model.settings.accentHex)
        NavigationSplitView {
            List(selection: $page) {
                ForEach(SidebarPage.allCases) { item in
                    Label(
                        String(localized: String.LocalizationValue(item.titleKey)),
                        systemImage: item.icon
                    )
                    .tag(item)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 190, ideal: 212, max: 260)
            .safeAreaInset(edge: .top, spacing: 0) {
                brandHeader(palette: palette)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                sidebarFooter
            }
        } detail: {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(AppBackdrop(palette: palette))
        }
        .tint(palette.base)
        .frame(minWidth: 1000, minHeight: 640)
        .toastOverlay(model.toast)
    }

    private func brandHeader(palette: BrandPalette) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(palette.gradient)
                    .frame(width: 34, height: 34)
                    .shadow(color: palette.glow, radius: 8, y: 3)
                Image(systemName: "circle.hexagongrid.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("Filee")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                Text(String(localized: "app.tagline_short"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    private var sidebarFooter: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider().opacity(0.5)
            Link(destination: URL(string: "https://github.com/libiao2333/Filee--swiftUI")!) {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                    Text("GitHub")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)

            Text(String(format: String(localized: "about.version_short"), Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"))
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary.opacity(0.8))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var content: some View {
        switch page ?? .home {
        case .home:
            HomeView()
        case .general:
            GeneralSettingsView()
        case .toolbar:
            DonutToolbarSettingsView()
        case .presets:
            PresetsView()
        case .theme:
            ThemeSettingsView()
        case .about:
            AboutView()
        }
    }
}

/// Menu bar extra content.
struct MenuBarContent: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(String(localized: "menubar.open")) {
            NSApp.activate(ignoringOtherApps: true)
            openWindow(id: "main")
        }
        Divider()
        Toggle(String(localized: "menubar.gestures"), isOn: Binding(
            get: { model.settings.gesturesEnabled },
            set: { newValue in
                model.settings.gesturesEnabled = newValue
                model.persistSettings()
            }
        ))
        Button(String(localized: "menubar.reset_donut")) {
            model.radial.hide()
        }
        Divider()
        Button(String(localized: "menubar.quit")) {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
#endif
