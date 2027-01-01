import SwiftUI
import FileeKit

/// Small card showing one selected file (thumbnail, name, size).
struct FileChip: View {
    let url: URL

    var body: some View {
        HStack(spacing: 8) {
            ThumbnailView(url: url, size: 32, cornerRadius: 8)
            VStack(alignment: .leading, spacing: 1) {
                Text(url.lastPathComponent)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: 120, alignment: .leading)
                if let size = Formatting.fileSize(of: url) {
                    Text(size)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
    }
}

/// A tappable preset card used by the format picker and the iOS convert flow.
struct PresetTile: View {
    let preset: Preset
    let title: String
    let caption: String?
    let palette: BrandPalette
    var isSelected: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(isSelected ? AnyShapeStyle(Color.white.opacity(0.22)) : AnyShapeStyle(palette.soft))
                    Image(systemName: preset.icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white : palette.base)
                }
                .frame(width: 32, height: 32)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if let caption, !caption.isEmpty {
                        Text(caption)
                            .font(.system(size: 10.5, weight: .medium))
                            .opacity(isSelected ? 0.8 : 0.55)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? AnyShapeStyle(palette.gradient) : AnyShapeStyle(Color.primary.opacity(0.045)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isSelected ? Color.clear : Color.primary.opacity(0.06), lineWidth: 0.7)
            )
        }
        .buttonStyle(.plain)
    }
}

#if os(macOS)
/// Sheet shown after dropping/picking files on Home: pick a format and convert.
struct FormatPickerSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let files: [URL]

    private let columns = [GridItem(.adaptive(minimum: 160), spacing: 10)]

    var body: some View {
        let palette = BrandPalette(hex: model.settings.accentHex)
        let presets = model.availablePresets(for: files)

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(String(localized: "picker.title"))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    Text(String(format: String(localized: "picker.subtitle"), files.count))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .brandIconButton()
                .keyboardShortcut(.cancelAction)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(files, id: \.self) { url in
                        FileChip(url: url)
                    }
                }
                .padding(.vertical, 1)
            }

            HStack {
                Text(String(localized: "picker.choose_format"))
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(String(format: String(localized: "picker.output_hint"), outputHint))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            if presets.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "questionmark.folder")
                        .font(.system(size: 34))
                        .foregroundStyle(.secondary)
                    Text(String(localized: "picker.empty"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(presets) { preset in
                            PresetTile(
                                preset: preset,
                                title: model.displayName(for: preset),
                                caption: tileCaption(preset),
                                palette: palette
                            ) {
                                model.convert(inputs: files, preset: preset)
                                dismiss()
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(22)
        .frame(width: 640, height: 480)
        .background(AppBackdrop(palette: palette))
    }

    private var outputHint: String {
        switch model.settings.outputLocation {
        case .sameFolder: return String(localized: "general.output_same")
        case .subfolder: return model.settings.subfolderName
        case .customFolder: return model.settings.customFolderPath ?? String(localized: "general.output_custom")
        }
    }

    private func tileCaption(_ preset: Preset) -> String {
        if preset.isSameAsSource {
            return String(localized: "donut.same_format")
        }
        if preset.action == .mergePDF {
            return String(format: String(localized: "picker.merge_count"), files.count)
        }
        if let quality = preset.quality, preset.targetFormat == "jpg" || preset.targetFormat == "heic" || preset.targetFormat == "avif" {
            return "\(Int((quality * 100).rounded()))%"
        }
        if let ext = FormatRegistry.format(id: preset.targetFormat)?.primaryExtension {
            return ".\(ext)"
        }
        return ""
    }
}
#endif
