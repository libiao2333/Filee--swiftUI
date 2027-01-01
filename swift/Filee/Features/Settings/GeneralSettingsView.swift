#if os(macOS)
import SwiftUI
import AppKit
import FileeKit

/// macOS General settings: gestures, output location, naming and progress ring.
struct GeneralSettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let palette = BrandPalette(hex: model.settings.accentHex)
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "general.title"))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                    Text(String(localized: "general.subtitle"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                gesturesGroup(model: model)
                outputGroup(model: model)
                namingGroup(model: model)
                feedbackGroup(model: model)
            }
            .padding(.horizontal, 32)
            .padding(.top, 26)
            .padding(.bottom, 40)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(AppBackdrop(palette: palette))
    }

    private func gesturesGroup(model: AppModel) -> some View {
        @Bindable var model = model
        let palette = BrandPalette(hex: model.settings.accentHex)
        return SettingsGroup(
            title: String(localized: "general.gestures"),
            subtitle: String(localized: "general.gestures_subtitle")
        ) {
            Toggle(isOn: $model.settings.gesturesEnabled) {
                SettingsRowLabel(
                    title: String(localized: "general.gestures_enabled"),
                    subtitle: String(localized: "general.gestures_enabled_subtitle")
                )
            }
            .toggleStyle(.switch)

            Divider().opacity(0.5)

            HStack {
                SettingsRowLabel(
                    title: String(localized: "general.trigger"),
                    subtitle: String(localized: "general.trigger_subtitle")
                )
                Spacer()
                Picker("", selection: $model.settings.triggerModifier) {
                    ForEach(TriggerModifier.allCases, id: \.self) { modifier in
                        Text("\(modifier.symbol) \(modifier.keyName)").tag(modifier)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 300)
                .disabled(!model.settings.gesturesEnabled)
            }

            Toggle(isOn: $model.settings.allowLateModifier) {
                SettingsRowLabel(
                    title: String(localized: "general.late_modifier"),
                    subtitle: String(localized: "general.late_modifier_subtitle")
                )
            }
            .toggleStyle(.switch)
            .disabled(!model.settings.gesturesEnabled)

            Divider().opacity(0.5)

            HStack {
                SettingsRowLabel(title: String(localized: "general.flip"), subtitle: String(localized: "general.flip_subtitle"))
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    Toggle(String(localized: "general.flip_tab"), isOn: $model.settings.flipWithTab)
                    Toggle(String(localized: "general.flip_wheel"), isOn: $model.settings.flipWithWheel)
                }
                .toggleStyle(.switch)
            }

            Divider().opacity(0.5)

            HStack(spacing: 10) {
                Image(systemName: model.accessibility.isTrusted ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(model.accessibility.isTrusted ? Color(hex: "#1D9E75") : Color.orange)
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.accessibility.isTrusted
                         ? String(localized: "permission.granted")
                         : String(localized: "permission.not_granted"))
                        .font(.system(size: 12.5, weight: .medium))
                    Text(String(localized: "permission.footnote"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !model.accessibility.isTrusted {
                    Button(String(localized: "permission.open_settings")) {
                        model.accessibility.openSystemSettings()
                    }
                    .brandButton(palette: palette, prominent: false, size: .small)
                }
            }
        }
    }

    private func outputGroup(model: AppModel) -> some View {
        @Bindable var model = model
        let palette = BrandPalette(hex: model.settings.accentHex)
        return SettingsGroup(
            title: String(localized: "general.output"),
            subtitle: String(localized: "general.output_subtitle")
        ) {
            HStack {
                SettingsRowLabel(title: String(localized: "general.output_location"))
                Spacer()
                Picker("", selection: $model.settings.outputLocation) {
                    Text(String(localized: "general.output_same")).tag(OutputLocation.sameFolder)
                    Text(String(localized: "general.output_subfolder")).tag(OutputLocation.subfolder)
                    Text(String(localized: "general.output_custom")).tag(OutputLocation.customFolder)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 340)
            }

            if model.settings.outputLocation == .subfolder {
                HStack {
                    SettingsRowLabel(
                        title: String(localized: "general.subfolder_name"),
                        subtitle: String(localized: "general.subfolder_name_subtitle")
                    )
                    Spacer()
                    TextField("Converted", text: $model.settings.subfolderName)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 220)
                }
            }

            if model.settings.outputLocation == .customFolder {
                HStack {
                    SettingsRowLabel(
                        title: String(localized: "general.custom_folder"),
                        subtitle: model.settings.customFolderPath ?? String(localized: "general.custom_folder_none")
                    )
                    Spacer()
                    Button(String(localized: "general.choose_folder")) {
                        chooseFolder()
                    }
                    .brandButton(palette: palette, prominent: false, size: .small)
                }
            }
        }
    }

    private func namingGroup(model: AppModel) -> some View {
        @Bindable var model = model
        return SettingsGroup(title: String(localized: "general.naming")) {
            HStack {
                SettingsRowLabel(
                    title: String(localized: "general.pattern"),
                    subtitle: String(localized: "general.pattern_subtitle")
                )
                Spacer()
                TextField("{name}", text: $model.settings.fileNamePattern)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12.5, design: .monospaced))
                    .frame(width: 220)
            }

            Divider().opacity(0.5)

            HStack {
                SettingsRowLabel(
                    title: String(localized: "general.conflict"),
                    subtitle: String(localized: "general.conflict_subtitle")
                )
                Spacer()
                Picker("", selection: $model.settings.conflictPolicy) {
                    Text(String(localized: "general.conflict_rename")).tag(ConflictPolicy.rename)
                    Text(String(localized: "general.conflict_overwrite")).tag(ConflictPolicy.overwrite)
                    Text(String(localized: "general.conflict_skip")).tag(ConflictPolicy.skip)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 340)
            }
        }
    }

    private func feedbackGroup(model: AppModel) -> some View {
        @Bindable var model = model
        return SettingsGroup(title: String(localized: "general.feedback")) {
            Toggle(isOn: $model.settings.openAfterConvert) {
                SettingsRowLabel(
                    title: String(localized: "general.open_after"),
                    subtitle: String(localized: "general.open_after_subtitle")
                )
            }
            .toggleStyle(.switch)

            Divider().opacity(0.5)

            HStack {
                SettingsRowLabel(
                    title: String(localized: "general.progress_ring"),
                    subtitle: String(localized: "general.progress_ring_subtitle")
                )
                Spacer()
                Picker("", selection: $model.settings.progressRingSeconds) {
                    Text(String(format: String(localized: "general.seconds"), 5)).tag(5)
                    Text(String(format: String(localized: "general.seconds"), 10)).tag(10)
                    Text(String(format: String(localized: "general.seconds"), 15)).tag(15)
                    Text(String(localized: "general.progress_keep")).tag(0)
                }
                .labelsHidden()
                .frame(width: 150)
            }
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = String(localized: "general.choose_folder")
        if panel.runModal() == .OK, let url = panel.url {
            model.settings.customFolderPath = url.path
            model.settings.outputLocation = .customFolder
        }
    }
}
#endif
