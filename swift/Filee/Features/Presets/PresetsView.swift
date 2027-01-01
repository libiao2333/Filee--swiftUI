#if os(macOS)
import SwiftUI
import FileeKit

/// macOS Presets page: browse, edit and create conversion presets.
struct PresetsView: View {
    @Environment(AppModel.self) private var model
    @State private var selectedID: String?
    @State private var draft: Preset?
    @State private var dirty = false

    var body: some View {
        let palette = BrandPalette(hex: model.settings.accentHex)
        HStack(spacing: 0) {
            presetList(palette: palette)
                .frame(width: 264)
            Divider()
            detail(palette: palette)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(AppBackdrop(palette: palette))
        .onAppear {
            if selectedID == nil {
                select(model.presets.first?.id)
            }
        }
    }

    // MARK: - List

    private func presetList(palette: BrandPalette) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(String(localized: "presets.title"))
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                Spacer()
                Button {
                    createPreset()
                } label: {
                    Label(String(localized: "presets.new"), systemImage: "plus")
                }
                .brandButton(palette: palette, prominent: true, size: .small)
            }
            .padding(.horizontal, 16)
            .padding(.top, 22)
            .padding(.bottom, 12)

            ScrollView {
                LazyVStack(spacing: 3) {
                    ForEach(model.presets) { preset in
                        let selected = preset.id == selectedID
                        Button {
                            select(preset.id)
                        } label: {
                            HStack(spacing: 9) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(selected ? AnyShapeStyle(Color.white.opacity(0.22)) : AnyShapeStyle(palette.soft))
                                    Image(systemName: preset.icon)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(selected ? Color.white : palette.base)
                                }
                                .frame(width: 26, height: 26)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(model.displayName(for: preset))
                                        .font(.system(size: 12.5, weight: selected ? .semibold : .medium))
                                        .lineLimit(1)
                                    Text(summary(preset))
                                        .font(.system(size: 10.5))
                                        .opacity(selected ? 0.8 : 0.55)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                                if !preset.isBuiltIn {
                                    Text(String(localized: "presets.custom_badge"))
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(selected ? Color.white.opacity(0.25) : palette.soft))
                                }
                            }
                            .foregroundStyle(selected ? Color.white : Color.primary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(selected ? AnyShapeStyle(palette.gradient) : AnyShapeStyle(Color.clear))
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }

            Divider()
            Button(String(localized: "presets.reset_builtin")) {
                model.resetPresets()
                select(selectedID)
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(palette.base)
            .padding(14)
        }
        .background(Color.primary.opacity(0.018))
    }

    // MARK: - Detail

    @ViewBuilder
    private func detail(palette: BrandPalette) -> some View {
        if let draft {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(palette.soft)
                            Image(systemName: draft.icon)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(palette.base)
                        }
                        .frame(width: 44, height: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.displayName(for: draft))
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                            Text(summary(draft))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }

                    SettingsGroup(title: String(localized: "presets.basic")) {
                        HStack {
                            SettingsRowLabel(title: String(localized: "presets.name"))
                            Spacer()
                            TextField("", text: Binding(
                                get: { self.draft?.name ?? "" },
                                set: { self.draft?.name = $0; self.draft?.nameKey = nil; self.dirty = true }
                            ))
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 220)
                        }

                        Divider().opacity(0.5)

                        HStack {
                            SettingsRowLabel(
                                title: String(localized: "presets.target"),
                                subtitle: draft.isSameAsSource ? String(localized: "presets.target_same_subtitle") : nil
                            )
                            Spacer()
                            Picker("", selection: Binding(
                                get: { self.draft?.targetFormat ?? "jpg" },
                                set: { self.draft?.targetFormat = $0; self.dirty = true }
                            )) {
                                Text(String(localized: "presets.target_same")).tag(Preset.sameAsSource)
                                ForEach(FormatRegistry.known.filter { $0.isWritable }, id: \.id) { format in
                                    Text("\(format.displayName) (.\(format.primaryExtension))").tag(format.id)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 220)
                        }

                        Divider().opacity(0.5)

                        HStack {
                            SettingsRowLabel(
                                title: String(localized: "presets.pattern"),
                                subtitle: String(localized: "general.pattern_subtitle")
                            )
                            Spacer()
                            TextField("{name}", text: Binding(
                                get: { self.draft?.outputPattern ?? "{name}" },
                                set: { self.draft?.outputPattern = $0; self.dirty = true }
                            ))
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12.5, design: .monospaced))
                            .frame(width: 220)
                        }
                    }

                    SettingsGroup(title: String(localized: "presets.image_options")) {
                        if draft.supportsQuality {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(String(localized: "presets.quality"))
                                        .font(.system(size: 12.5, weight: .medium))
                                    Spacer()
                                    Text("\(Int(((draft.quality ?? 0.85) * 100).rounded()))%")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                }
                                Slider(value: Binding(
                                    get: { self.draft?.quality ?? 0.85 },
                                    set: { self.draft?.quality = $0; self.dirty = true }
                                ), in: 0.1...1.0, step: 0.05)
                            }
                            Divider().opacity(0.5)
                        }

                        Toggle(isOn: Binding(
                            get: { (self.draft?.resizePercent ?? 0) > 0 },
                            set: { enabled in
                                self.draft?.resizePercent = enabled ? 50 : nil
                                self.dirty = true
                            }
                        )) {
                            SettingsRowLabel(
                                title: String(localized: "presets.resize"),
                                subtitle: String(localized: "presets.resize_subtitle")
                            )
                        }
                        .toggleStyle(.switch)

                        if (draft.resizePercent ?? 0) > 0 {
                            HStack {
                                Slider(value: Binding(
                                    get: { self.draft?.resizePercent ?? 50 },
                                    set: { self.draft?.resizePercent = $0; self.dirty = true }
                                ), in: 10...100, step: 5)
                                Text("\(Int(draft.resizePercent ?? 50))%")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                                    .frame(width: 42, alignment: .trailing)
                            }
                        }

                        Divider().opacity(0.5)

                        Toggle(isOn: Binding(
                            get: { self.draft?.grayscale ?? false },
                            set: { self.draft?.grayscale = $0; self.dirty = true }
                        )) {
                            SettingsRowLabel(
                                title: String(localized: "presets.grayscale"),
                                subtitle: String(localized: "presets.grayscale_subtitle")
                            )
                        }
                        .toggleStyle(.switch)

                        Divider().opacity(0.5)

                        Toggle(isOn: Binding(
                            get: { self.draft?.onlyIfSmaller ?? false },
                            set: { self.draft?.onlyIfSmaller = $0; self.dirty = true }
                        )) {
                            SettingsRowLabel(
                                title: String(localized: "presets.only_smaller"),
                                subtitle: String(localized: "presets.only_smaller_subtitle")
                            )
                        }
                        .toggleStyle(.switch)
                    }

                    HStack(spacing: 10) {
                        Button(String(localized: "presets.save")) {
                            model.updatePreset(draft)
                            dirty = false
                            model.showToast(String(localized: "presets.saved"))
                        }
                        .brandButton(palette: palette, prominent: true)
                        .disabled(!dirty)
                        .opacity(dirty ? 1 : 0.45)

                        if !draft.isBuiltIn {
                            Button(role: .destructive) {
                                model.deletePreset(id: draft.id)
                                select(model.presets.first?.id)
                            } label: {
                                Label(String(localized: "presets.delete"), systemImage: "trash")
                            }
                            .brandButton(palette: palette, prominent: false)
                        }

                        Spacer()

                        if dirty {
                            Text(String(localized: "presets.unsaved"))
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 24)
                .frame(maxWidth: 640, alignment: .leading)
            }
        } else {
            VStack(spacing: 10) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 30))
                    .foregroundStyle(.secondary)
                Text(String(localized: "presets.empty_selection"))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Helpers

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

    private func select(_ id: String?) {
        selectedID = id
        draft = id.flatMap { model.preset(id: $0) }
        dirty = false
    }

    private func createPreset() {
        let suffix = UUID().uuidString.prefix(6).lowercased()
        let preset = Preset(
            id: "custom-\(suffix)",
            name: String(localized: "presets.new_name"),
            targetFormat: "jpg",
            quality: 0.85,
            outputPattern: "{name}",
            icon: "sparkles",
            isBuiltIn: false
        )
        model.addCustomPreset(preset)
        selectedID = preset.id
        draft = preset
        dirty = false
    }
}
#endif
