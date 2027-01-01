#if os(iOS)
import SwiftUI
import FileeKit

/// iOS Settings tab: appearance, accent colour, presets, output and about.
struct SettingsiOSView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let palette = BrandPalette(hex: model.settings.accentHex)
        NavigationStack {
            Form {
                Section {
                    Picker(String(localized: "settings.appearance_mode"), selection: $model.settings.appearance) {
                        Text(String(localized: "theme.appearance_system")).tag(AppearanceMode.system)
                        Text(String(localized: "theme.appearance_light")).tag(AppearanceMode.light)
                        Text(String(localized: "theme.appearance_dark")).tag(AppearanceMode.dark)
                    }
                } header: {
                    Text(String(localized: "theme.appearance"))
                }

                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(AccentPalette.choices) { choice in
                                let selected = model.settings.accentHex.lowercased() == choice.hex.lowercased()
                                Button {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                        model.settings.accentHex = choice.hex
                                    }
                                } label: {
                                    ZStack {
                                        Circle()
                                            .fill(LinearGradient(
                                                colors: [Color(hex: choice.hex), Color(hex: choice.hex).mixed(with: .black, amount: 0.25)],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            ))
                                            .frame(width: 32, height: 32)
                                        if selected {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .overlay(
                                        Circle()
                                            .strokeBorder(palette.base.opacity(selected ? 0.9 : 0), lineWidth: 2)
                                            .padding(-4)
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(String(localized: String.LocalizationValue(choice.nameKey)))
                            }
                        }
                        .padding(.vertical, 6)
                        .padding(.horizontal, 4)
                    }
                } header: {
                    Text(String(localized: "theme.accent"))
                }

                Section {
                    NavigationLink {
                        PresetsListiOSView()
                    } label: {
                        Label(String(localized: "settings.manage_presets"), systemImage: "slider.horizontal.3")
                    }
                } header: {
                    Text(String(localized: "presets.title"))
                } footer: {
                    Text(String(localized: "settings.presets_footer"))
                }

                Section {
                    Picker(String(localized: "general.conflict"), selection: $model.settings.conflictPolicy) {
                        Text(String(localized: "general.conflict_rename")).tag(ConflictPolicy.rename)
                        Text(String(localized: "general.conflict_overwrite")).tag(ConflictPolicy.overwrite)
                        Text(String(localized: "general.conflict_skip")).tag(ConflictPolicy.skip)
                    }
                    LabeledContent(String(localized: "settings.output_folder"), value: "Files › Filee › Converted")
                } header: {
                    Text(String(localized: "general.output"))
                } footer: {
                    Text(String(localized: "settings.output_footer"))
                }

                Section {
                    NavigationLink {
                        AboutView()
                    } label: {
                        Label(String(localized: "settings.about_filee"), systemImage: "info.circle")
                    }
                }
            }
            .navigationTitle(String(localized: "settings.title"))
            .tint(palette.base)
        }
    }
}

/// Read-only list of presets on iOS with a reset action.
struct PresetsListiOSView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let palette = BrandPalette(hex: model.settings.accentHex)
        List {
            Section {
                ForEach(model.presets) { preset in
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(palette.soft)
                                .frame(width: 30, height: 30)
                            Image(systemName: preset.icon)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(palette.base)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(model.displayName(for: preset))
                                    .font(.system(size: 14, weight: .medium))
                                if !preset.isBuiltIn {
                                    Text(String(localized: "presets.custom_badge"))
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .foregroundStyle(palette.base)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1.5)
                                        .background(Capsule().fill(palette.soft))
                                }
                            }
                            Text(summary(preset))
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            } footer: {
                Text(String(localized: "settings.presets_footer"))
            }
        }
        .navigationTitle(String(localized: "presets.title"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(String(localized: "presets.reset_builtin")) {
                    model.resetPresets()
                    model.showToast(String(localized: "presets.saved"))
                }
            }
        }
    }

    private func summary(_ preset: Preset) -> String {
        if preset.action == .mergePDF {
            return String(localized: "presets.summary_merge")
        }
        if preset.isSameAsSource {
            return String(localized: "presets.summary_same")
        }
        let target = FormatRegistry.format(id: preset.targetFormat)?.displayName ?? preset.targetFormat.uppercased()
        if let quality = preset.quality, preset.targetFormat == "jpg" || preset.targetFormat == "heic" || preset.targetFormat == "avif" {
            return "→ \(target) · \(Int((quality * 100).rounded()))%"
        }
        return "→ \(target)"
    }
}
#endif
