import SwiftUI
import FileeKit

/// Shared About page (macOS settings page and iOS Settings → About).
struct AboutView: View {
    @Environment(AppModel.self) private var model

    private var version: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        let palette = BrandPalette(hex: model.settings.accentHex)
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(palette.gradient)
                            .frame(width: 84, height: 84)
                            .shadow(color: palette.glow, radius: 16, y: 6)
                        Image(systemName: "circle.hexagongrid.fill")
                            .font(.system(size: 40, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    Text("Filee")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                    Text(String(localized: "app.tagline"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    Text(String(format: String(localized: "about.version"), version))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.primary.opacity(0.06)))
                }
                .padding(.top, 8)

                Text(String(localized: "about.description"))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 460)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 10)], spacing: 10) {
                    featureCard(icon: "circle.hexagongrid.fill", titleKey: "about.feature_donut_title", bodyKey: "about.feature_donut_body", palette: palette)
                    featureCard(icon: "lock.shield.fill", titleKey: "about.feature_local_title", bodyKey: "about.feature_local_body", palette: palette)
                    featureCard(icon: "square.stack.3d.up.fill", titleKey: "about.feature_formats_title", bodyKey: "about.feature_formats_body", palette: palette)
                    featureCard(icon: "clock.arrow.circlepath", titleKey: "about.feature_history_title", bodyKey: "about.feature_history_body", palette: palette)
                }
                .frame(maxWidth: 560)

                VStack(spacing: 8) {
                    Link(destination: URL(string: "https://github.com/libiao2333/Filee--swiftUI")!) {
                        Label("GitHub", systemImage: "link")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(palette.base)
                    }
                    Text(String(localized: "about.credits"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 4)
                .padding(.bottom, 20)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity)
        }
        .background(AppBackdrop(palette: palette))
    }

    private func featureCard(icon: String, titleKey: String, bodyKey: String, palette: BrandPalette) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(palette.base)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(String(localized: String.LocalizationValue(titleKey)))
                    .font(.system(size: 12.5, weight: .semibold))
                Text(String(localized: String.LocalizationValue(bodyKey)))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .cardSurface(cornerRadius: 12, padding: 12)
    }
}
