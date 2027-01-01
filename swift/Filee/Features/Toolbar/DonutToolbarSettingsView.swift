#if os(macOS)
import SwiftUI
import FileeKit

/// macOS "Donut toolbar" page: choose a profile, preview its donut and arrange front/back slices.
struct DonutToolbarSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var selectedProfileID: String = "images"
    @State private var face: DonutFace = .front
    @State private var hoverIndex: Int?
    @State private var flipAngle: Double = 0

    var body: some View {
        let palette = BrandPalette(hex: model.settings.accentHex)
        let profile = model.profiles.first(where: { $0.id == selectedProfileID }) ?? model.profiles.first

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "toolbar.title"))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                    Text(String(localized: "toolbar.subtitle"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                HStack(alignment: .top, spacing: 18) {
                    profileList(palette: palette)
                        .frame(width: 200)
                    if let profile {
                        previewCard(profile: profile, palette: palette)
                            .frame(maxWidth: .infinity)
                    }
                }

                if let profile {
                    HStack(alignment: .top, spacing: 18) {
                        faceEditor(
                            title: String(localized: "toolbar.face_front_title"),
                            subtitle: String(localized: "toolbar.face_front_subtitle"),
                            presetIDs: profile.front,
                            face: .front,
                            profile: profile,
                            palette: palette
                        )
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        faceEditor(
                            title: String(localized: "toolbar.face_back_title"),
                            subtitle: String(localized: "toolbar.face_back_subtitle"),
                            presetIDs: profile.back,
                            face: .back,
                            profile: profile,
                            palette: palette
                        )
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    }

                    addableSection(profile: profile, palette: palette)

                    HStack {
                        Spacer()
                        Button(String(localized: "toolbar.reset")) {
                            model.resetProfiles()
                            if model.profiles.first(where: { $0.id == selectedProfileID }) == nil {
                                selectedProfileID = model.profiles.first?.id ?? "images"
                            }
                            face = .front
                        }
                        .brandButton(palette: palette, prominent: false, size: .small)
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 26)
            .padding(.bottom, 40)
        }
        .background(AppBackdrop(palette: palette))
    }

    // MARK: - Profile list

    private func profileList(palette: BrandPalette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(String(localized: "toolbar.profiles"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
            ForEach(model.profiles) { profile in
                let selected = profile.id == selectedProfileID
                Button {
                    selectedProfileID = profile.id
                    face = .front
                    hoverIndex = nil
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: profile.icon)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(selected ? palette.base : Color.secondary)
                            .frame(width: 22)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(model.displayName(for: profile))
                                .font(.system(size: 12.5, weight: selected ? .semibold : .medium))
                                .lineLimit(1)
                            Text("\(profile.front.count) + \(profile.back.count)")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(selected ? palette.soft : Color.clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .cardSurface(cornerRadius: 14, padding: 8)
    }

    // MARK: - Live preview

    private func previewCard(profile: ToolbarProfile, palette: BrandPalette) -> some View {
        let slices = model.slices(for: profile, face: face, files: [])
        let radius = min(CGFloat(model.settings.donutRadius), 148)
        return VStack(spacing: 10) {
            HStack {
                Text(String(localized: "toolbar.preview"))
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Picker("", selection: $face) {
                    Text(String(format: String(localized: "toolbar.face_front"), profile.front.count)).tag(DonutFace.front)
                    Text(String(format: String(localized: "toolbar.face_back"), profile.back.count)).tag(DonutFace.back)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 150)
                .onChange(of: face) { _, _ in hoverIndex = nil }
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)

            DonutView(
                slices: slices,
                profileName: model.displayName(for: profile),
                face: face,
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
        .brandPanel(cornerRadius: 16, palette: palette)
    }

    // MARK: - Editor

    private func faceEditor(
        title: String,
        subtitle: String,
        presetIDs: [String],
        face: DonutFace,
        profile: ToolbarProfile,
        palette: BrandPalette
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(presetIDs.count) / \(FormatRegistry.maxSlicesPerFace)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            VStack(spacing: 4) {
                if presetIDs.isEmpty {
                    Text(String(localized: "toolbar.face_empty"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 14)
                } else {
                    ForEach(Array(presetIDs.enumerated()), id: \.element) { index, presetID in
                        if let preset = model.preset(id: presetID) {
                            presetRow(
                                preset: preset,
                                index: index,
                                count: presetIDs.count,
                                face: face,
                                profile: profile,
                                palette: palette
                            )
                        }
                    }
                }
            }
            .cardSurface(cornerRadius: 12, padding: 6)
        }
    }

    private func presetRow(
        preset: Preset,
        index: Int,
        count: Int,
        face: DonutFace,
        profile: ToolbarProfile,
        palette: BrandPalette
    ) -> some View {
        HStack(spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(palette.soft)
                Image(systemName: preset.icon)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(palette.base)
            }
            .frame(width: 26, height: 26)
            Text(model.displayName(for: preset))
                .font(.system(size: 12.5, weight: .medium))
                .lineLimit(1)
            Spacer(minLength: 4)
            Button {
                model.movePreset(id: preset.id, in: profile.id, face: face, offset: -1)
            } label: {
                Image(systemName: "chevron.up")
            }
            .brandIconButton()
            .disabled(index == 0)
            .opacity(index == 0 ? 0.35 : 1)
            Button {
                model.movePreset(id: preset.id, in: profile.id, face: face, offset: 1)
            } label: {
                Image(systemName: "chevron.down")
            }
            .brandIconButton()
            .disabled(index == count - 1)
            .opacity(index == count - 1 ? 0.35 : 1)
            Button {
                model.removePreset(id: preset.id, from: profile.id, face: face)
            } label: {
                Image(systemName: "minus")
            }
            .brandIconButton()
            .help(String(localized: "toolbar.remove"))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.03))
        )
    }

    private func addableSection(profile: ToolbarProfile, palette: BrandPalette) -> some View {
        let addable = model.addablePresets(for: profile)
        return VStack(alignment: .leading, spacing: 8) {
            Text(String(localized: "toolbar.addable"))
                .font(.system(size: 13, weight: .semibold))
            if addable.isEmpty {
                Text(String(localized: "toolbar.addable_empty"))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 4) {
                    ForEach(addable) { preset in
                        HStack(spacing: 9) {
                            Image(systemName: preset.icon)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 24)
                            Text(model.displayName(for: preset))
                                .font(.system(size: 12.5, weight: .medium))
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Button(String(localized: "toolbar.add_front")) {
                                model.addPreset(id: preset.id, to: profile.id, face: .front)
                            }
                            .brandButton(palette: palette, prominent: false, size: .small)
                            .disabled(profile.front.count >= FormatRegistry.maxSlicesPerFace)
                            Button(String(localized: "toolbar.add_back")) {
                                model.addPreset(id: preset.id, to: profile.id, face: .back)
                            }
                            .brandButton(palette: palette, prominent: false, size: .small)
                            .disabled(profile.back.count >= FormatRegistry.maxSlicesPerFace)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                    }
                }
                .cardSurface(cornerRadius: 12, padding: 6)
            }
        }
    }

    private func flip() {
        withAnimation(.easeIn(duration: 0.13)) {
            flipAngle = 90
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 130_000_000)
            face = face == .front ? .back : .front
            hoverIndex = nil
            flipAngle = -90
            withAnimation(.easeOut(duration: 0.16)) {
                flipAngle = 0
            }
        }
    }
}
#endif
