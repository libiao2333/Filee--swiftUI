#if os(macOS)
import SwiftUI
import FileeKit

/// macOS Theme settings: appearance, accent colour and live donut preview.
struct ThemeSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var previewFace: DonutFace = .front
    @State private var flipAngle: Double = 0
    @State private var hoverIndex: Int?

    var body: some View {
        @Bindable var model = model
        let palette = BrandPalette(hex: model.settings.accentHex)

        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "theme.title"))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                    Text(String(localized: "theme.subtitle"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                HStack(alignment: .top, spacing: 24) {
                    VStack(alignment: .leading, spacing: 20) {
                        appearanceGroup(model: model)
                        accentGroup(model: model, palette: palette)
                        donutGroup(model: model, palette: palette)
                    }
                    .frame(maxWidth: 360)

                    previewPanel(palette: palette)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 32)
            .padding(.top, 26)
            .padding(.bottom, 40)
        }
        .background(AppBackdrop(palette: palette))
    }

    private func appearanceGroup(model: AppModel) -> some View {
        @Bindable var model = model
        return SettingsGroup(title: String(localized: "theme.appearance")) {
            Picker("", selection: $model.settings.appearance) {
                Text(String(localized: "theme.appearance_system")).tag(AppearanceMode.system)
                Text(String(localized: "theme.appearance_light")).tag(AppearanceMode.light)
                Text(String(localized: "theme.appearance_dark")).tag(AppearanceMode.dark)
            }
            .labelsHidden()
            .pickerStyle(.segmented)
        }
    }

    private func accentGroup(model: AppModel, palette: BrandPalette) -> some View {
        @Bindable var model = model
        let columns = [GridItem(.adaptive(minimum: 76), spacing: 12)]
        return SettingsGroup(
            title: String(localized: "theme.accent"),
            subtitle: String(localized: "theme.accent_subtitle")
        ) {
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(AccentPalette.choices) { choice in
                    let selected = model.settings.accentHex.lowercased() == choice.hex.lowercased()
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                            model.settings.accentHex = choice.hex
                        }
                    } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                Circle()
                                    .fill(LinearGradient(
                                        colors: [Color(hex: choice.hex), Color(hex: choice.hex).mixed(with: .black, amount: 0.25)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ))
                                    .frame(width: 34, height: 34)
                                if selected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }
                            .overlay(
                                Circle()
                                    .strokeBorder(palette.base.opacity(selected ? 0.9 : 0), lineWidth: 2)
                                    .padding(-4)
                            )
                            Text(String(localized: String.LocalizationValue(choice.nameKey)))
                                .font(.system(size: 11, weight: selected ? .semibold : .regular))
                                .foregroundStyle(selected ? Color.primary : Color.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func donutGroup(model: AppModel, palette: BrandPalette) -> some View {
        @Bindable var model = model
        return SettingsGroup(title: String(localized: "theme.donut")) {
            sliderRow(
                title: String(localized: "theme.radius"),
                value: $model.settings.donutRadius,
                range: 110...220,
                display: "\(Int(model.settings.donutRadius)) pt"
            )
            sliderRow(
                title: String(localized: "theme.hole"),
                value: $model.settings.holeRatio,
                range: 0.28...0.6,
                display: "\(Int(model.settings.holeRatio * 100))%"
            )
            sliderRow(
                title: String(localized: "theme.opacity"),
                value: $model.settings.donutOpacity,
                range: 0.5...1,
                display: "\(Int(model.settings.donutOpacity * 100))%"
            )
            Divider().opacity(0.5)
            Toggle(String(localized: "theme.show_captions"), isOn: $model.settings.showCaptions)
                .toggleStyle(.switch)
            Divider().opacity(0.5)
            HStack {
                Spacer()
                Button(String(localized: "theme.reset")) {
                    withAnimation {
                        model.settings.appearance = .system
                        model.settings.accentHex = "#7F77DD"
                        model.settings.donutRadius = 150
                        model.settings.holeRatio = 0.42
                        model.settings.donutOpacity = 0.96
                        model.settings.showCaptions = true
                    }
                }
                .brandButton(palette: palette, prominent: false, size: .small)
            }
        }
    }

    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>, display: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                Spacer()
                Text(display)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Slider(value: value, in: range)
        }
    }

    private func previewPanel(palette: BrandPalette) -> some View {
        let imagesProfile = model.profiles.first(where: { $0.id == "images" }) ?? model.profiles.first
        let profile = imagesProfile
        let slices = profile.map { model.slices(for: $0, face: previewFace, files: []) } ?? []
        let profileName = profile.map { model.displayName(for: $0) } ?? "Images"
        let radius = min(CGFloat(model.settings.donutRadius), 130)

        return VStack(spacing: 12) {
            HStack {
                Text(String(localized: "theme.preview"))
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(previewFace == .front
                     ? String(localized: "theme.face_front")
                     : String(localized: "theme.face_back"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.base)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(palette.soft))
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)

            DonutView(
                slices: slices,
                profileName: profileName,
                face: previewFace,
                palette: palette,
                outerRadius: radius,
                holeRatio: CGFloat(model.settings.holeRatio),
                opacity: model.settings.donutOpacity,
                showCaptions: model.settings.showCaptions,
                filesCount: 0,
                hoveredIndex: hoverIndex,
                phase: .browsing,
                interactive: true,
                onFlip: { flip() },
                onHoverChange: { hoverIndex = $0 }
            )
            .rotation3DEffect(.degrees(flipAngle), axis: (x: 0, y: 1, z: 0), perspective: 0.45)

            HStack(spacing: 8) {
                Button {
                    flip()
                } label: {
                    Label(String(localized: "theme.flip"), systemImage: "arrow.triangle.2.circlepath")
                }
                .brandButton(palette: palette, prominent: false, size: .small)
                Text(String(localized: "theme.preview_hint"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity)
        .brandPanel(cornerRadius: 18, palette: palette)
    }

    private func flip() {
        withAnimation(.easeIn(duration: 0.13)) {
            flipAngle = 90
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 130_000_000)
            previewFace = previewFace == .front ? .back : .front
            hoverIndex = nil
            flipAngle = -90
            withAnimation(.easeOut(duration: 0.16)) {
                flipAngle = 0
            }
        }
    }
}
#endif
