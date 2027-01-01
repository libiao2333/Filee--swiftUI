#if os(iOS)
import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import FileeKit

/// iOS Home tab: hero card with import actions and recent conversions.
struct HomeiOSView: View {
    @Environment(AppModel.self) private var model
    @State private var showFileImporter = false
    @State private var showPhotoPicker = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var selectedFiles: [URL] = []
    @State private var showConvert = false
    @State private var previewURL: URL?
    @State private var isImporting = false

    var body: some View {
        let palette = BrandPalette(hex: model.settings.accentHex)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    heroCard(palette: palette)
                    categoryRow(palette: palette)
                    recentSection(palette: palette)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .background(PlatformColors.windowBackground)
            .navigationTitle("Filee")
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(isPresented: $showConvert) {
                ConvertFlowView(files: selectedFiles)
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.item],
                allowsMultipleSelection: true
            ) { result in
                if case .success(let urls) = result {
                    let copied = ImportHelper.copyToInbox(urls)
                    if !copied.isEmpty {
                        selectedFiles = copied
                        showConvert = true
                    }
                }
            }
            .photosPicker(isPresented: $showPhotoPicker, selection: $photoItems, maxSelectionCount: 30, matching: .images)
            .onChange(of: photoItems) { _, items in
                guard !items.isEmpty else { return }
                Task {
                    isImporting = true
                    let urls = await ImportHelper.importPhotos(items)
                    isImporting = false
                    photoItems = []
                    if !urls.isEmpty {
                        selectedFiles = urls
                        showConvert = true
                    }
                }
            }
            .quickLookPreview($previewURL)
            .overlay {
                if isImporting {
                    ZStack {
                        Color.black.opacity(0.18).ignoresSafeArea()
                        ProgressView(String(localized: "home.importing"))
                            .padding(18)
                            .adaptiveGlass(in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }
        }
    }

    // MARK: - Hero

    private func heroCard(palette: BrandPalette) -> some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(palette.gradient)

            // Decorative rings
            Circle()
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 26)
                .frame(width: 230, height: 230)
                .offset(x: 190, y: -70)
            Circle()
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 16)
                .frame(width: 140, height: 140)
                .offset(x: 235, y: -15)

            VStack(alignment: .leading, spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 52, height: 52)
                    Image(systemName: "arrow.up.doc.fill")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(String(localized: "ios.hero_title"))
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(String(localized: "ios.hero_subtitle"))
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.82))
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 10) {
                    Button {
                        showFileImporter = true
                    } label: {
                        Label(String(localized: "ios.choose_files"), systemImage: "folder.fill")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(palette.deep)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(Color.white))
                    }
                    .buttonStyle(.plain)

                    Button {
                        showPhotoPicker = true
                    } label: {
                        Label(String(localized: "ios.choose_photos"), systemImage: "photo.on.rectangle")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(Color.white.opacity(0.18)))
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 2)
            }
            .padding(20)
        }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .shadow(color: palette.glow.opacity(0.55), radius: 18, y: 8)
    }

    // MARK: - Categories

    private func categoryRow(palette: BrandPalette) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(FormatCategory.allCases, id: \.self) { category in
                    HStack(spacing: 6) {
                        Image(systemName: categoryIcon(category))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.base)
                        Text(String(localized: String.LocalizationValue(category.localizationKey)))
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .adaptiveGlass(in: Capsule(), tint: palette.base.opacity(0.14), fallback: .ultraThinMaterial)
                }
            }
            .padding(.horizontal, 1)
        }
    }

    private func categoryIcon(_ category: FormatCategory) -> String {
        switch category {
        case .image: return "photo"
        case .pdf: return "doc.richtext"
        case .audio: return "waveform"
        case .video: return "film"
        case .text: return "doc.text"
        }
    }

    // MARK: - Recent

    private func recentSection(palette: BrandPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(String(localized: "home.recent"))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Spacer()
                if !model.history.entries.isEmpty {
                    Text(String(format: String(localized: "home.recent_total"), model.history.entries.count))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            if model.history.entries.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 26))
                        .foregroundStyle(palette.base.opacity(0.7))
                    Text(String(localized: "home.recent_empty"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26)
                .cardSurface(cornerRadius: 18, padding: 0)
            } else {
                VStack(spacing: 2) {
                    ForEach(model.history.entries.prefix(5)) { entry in
                        let outputs = model.history.resolvedOutputs(for: entry)
                        RecentRow(
                            entry: entry,
                            outputs: outputs,
                            palette: palette,
                            onOpen: { previewURL = $0 },
                            onReveal: { _ in },
                            onRemove: { model.history.remove(id: entry.id) }
                        )
                        if entry.id != model.history.entries.prefix(5).last?.id {
                            Divider().opacity(0.45).padding(.leading, 66)
                        }
                    }
                }
                .cardSurface(cornerRadius: 18, padding: 6)
            }
        }
    }
}
#endif
