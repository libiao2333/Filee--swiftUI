#if os(iOS)
import SwiftUI
import UniformTypeIdentifiers
import FileeKit

/// iOS conversion flow: selected files → choose format → progress → result.
struct ConvertFlowView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var files: [URL]
    @State private var selectedPresetID: String?
    @State private var phase: Phase = .configuring
    @State private var jobID: UUID?
    @State private var showResult = false
    @State private var showAddFiles = false

    enum Phase {
        case configuring
        case converting
    }

    init(files: [URL]) {
        _files = State(initialValue: files)
    }

    var body: some View {
        let palette = BrandPalette(hex: model.settings.accentHex)
        Group {
            switch phase {
            case .configuring:
                configuringView(palette: palette)
            case .converting:
                convertingView(palette: palette)
            }
        }
        .background(PlatformColors.windowBackground)
        .navigationTitle(phase == .configuring
                         ? String(localized: "ios.convert_title")
                         : String(localized: "ios.converting_title"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(phase == .converting)
        .sheet(isPresented: $showResult, onDismiss: {
            if let jobID, model.queue.job(id: jobID)?.state == .succeeded {
                dismiss()
            }
        }) {
            if let jobID, let job = model.queue.job(id: jobID) {
                ResultView(job: job)
                    .environment(model)
            }
        }
        .onAppear {
            if selectedPresetID == nil {
                selectedPresetID = model.availablePresets(for: files).first?.id
            }
        }
        .fileImporter(
            isPresented: $showAddFiles,
            allowedContentTypes: [.item],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result {
                let copied = ImportHelper.copyToInbox(urls)
                if !copied.isEmpty {
                    files.append(contentsOf: copied)
                }
            }
        }
    }

    // MARK: - Configuring

    private func configuringView(palette: BrandPalette) -> some View {
        let available = model.availablePresets(for: files)
        let groups = groupedPresets(available)
        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                filesSection(palette: palette)
                presetSection(groups: groups, palette: palette)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            startBar(palette: palette, canStart: selectedPresetID != nil && !files.isEmpty)
        }
    }

    private func filesSection(palette: BrandPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(String(localized: "ios.selected_files"))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                Text("\(files.count)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.base)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(palette.soft))
                Spacer()
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(files, id: \.self) { url in
                        fileCard(url: url, palette: palette)
                    }
                    addCard(palette: palette)
                }
                .padding(.vertical, 2)
                .padding(.horizontal, 1)
            }
        }
    }

    private func fileCard(url: URL, palette: BrandPalette) -> some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                ThumbnailView(url: url, size: 64, cornerRadius: 14)
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        files.removeAll { $0 == url }
                        ensureSelectionValid()
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, Color.black.opacity(0.45))
                }
                .buttonStyle(.plain)
                .offset(x: 5, y: -5)
            }
            Text(url.lastPathComponent)
                .font(.system(size: 10.5, weight: .medium))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(width: 74)
            if let size = Formatting.fileSize(of: url) {
                Text(size)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func addCard(palette: BrandPalette) -> some View {
        Button {
            showAddFiles = true
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(palette.softer)
                        .frame(width: 64, height: 64)
                    Image(systemName: "plus")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(palette.base)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(palette.base.opacity(0.25), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                )
                Text(String(localized: "ios.add_more"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 74)
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
    }

    private func presetSection(groups: [(FormatCategory, [Preset])], palette: BrandPalette) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(String(localized: "picker.choose_format"))
                .font(.system(size: 15, weight: .bold, design: .rounded))

            if groups.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "questionmark.folder")
                        .font(.system(size: 28))
                        .foregroundStyle(.secondary)
                    Text(String(localized: "picker.empty"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .cardSurface(cornerRadius: 18, padding: 0)
            } else {
                ForEach(groups, id: \.0) { category, presets in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: categoryIcon(category))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(palette.base)
                            Text(String(localized: String.LocalizationValue(category.localizationKey)))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                            ForEach(presets) { preset in
                                PresetTile(
                                    preset: preset,
                                    title: model.displayName(for: preset),
                                    caption: tileCaption(preset),
                                    palette: palette,
                                    isSelected: selectedPresetID == preset.id
                                ) {
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                        selectedPresetID = preset.id
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func startBar(palette: BrandPalette, canStart: Bool) -> some View {
        VStack(spacing: 8) {
            if let preset = selectedPresetID.flatMap({ model.preset(id: $0) }) {
                Text(String(format: String(localized: "ios.will_convert"), files.count, model.displayName(for: preset)))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Button {
                start(palette: palette)
            } label: {
                Label(String(localized: "ios.start_convert"), systemImage: "wand.and.stars")
                    .font(.system(size: 15.5, weight: .semibold))
                    .frame(maxWidth: .infinity)
            }
            .brandButton(palette: palette, prominent: true, size: .large)
            .buttonBorderShape(.capsule)
            .disabled(!canStart)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
    }

    // MARK: - Converting

    private func convertingView(palette: BrandPalette) -> some View {
        let job = jobID.flatMap { model.queue.job(id: $0) }
        let progress = job?.progress ?? 0
        return VStack(spacing: 20) {
            Spacer(minLength: 12)

            ZStack {
                ProgressRing(progress: progress, size: 172, lineWidth: 13, palette: palette)
                VStack(spacing: 2) {
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(String(localized: "donut.converting"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            VStack(spacing: 4) {
                Text(job?.presetName ?? "")
                    .font(.system(size: 16, weight: .semibold))
                Text(String(format: String(localized: "home.files_count"), files.count))
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 0) {
                ForEach(Array(files.enumerated()), id: \.element) { index, url in
                    HStack(spacing: 10) {
                        ThumbnailView(url: url, size: 30, cornerRadius: 7)
                        Text(url.lastPathComponent)
                            .font(.system(size: 12.5, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Image(systemName: fileDone(index: index, progress: progress, total: files.count) ? "checkmark.circle.fill" : "circle.dotted")
                            .font(.system(size: 15))
                            .foregroundStyle(fileDone(index: index, progress: progress, total: files.count) ? Color(hex: "#1D9E75") : Color.secondary.opacity(0.6))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    if index < files.count - 1 {
                        Divider().opacity(0.4).padding(.leading, 52)
                    }
                }
            }
            .cardSurface(cornerRadius: 16, padding: 0)
            .padding(.horizontal, 20)

            Spacer(minLength: 12)

            Button {
                if let jobID { model.queue.cancel(id: jobID) }
                self.jobID = nil
                withAnimation { phase = .configuring }
            } label: {
                Text(String(localized: "job.cancel"))
                    .font(.system(size: 14, weight: .semibold))
            }
            .brandButton(palette: palette, prominent: false)
            .padding(.bottom, 14)
        }
        .task(id: jobID) {
            guard let jobID else { return }
            while !Task.isCancelled {
                if let job = model.queue.job(id: jobID), job.isFinished {
                    if job.state == .succeeded, !job.outputs.isEmpty {
                        showResult = true
                    } else if job.state == .cancelled {
                        // User cancelled: stay in configuring.
                    } else {
                        model.showToast(job.errorMessage ?? String(localized: "toast.failed"), isError: true)
                        withAnimation { phase = .configuring }
                    }
                    return
                }
                try? await Task.sleep(nanoseconds: 80_000_000)
            }
        }
    }

    private func fileDone(index: Int, progress: Double, total: Int) -> Bool {
        guard total > 0 else { return false }
        return progress >= Double(index + 1) / Double(total) - 0.001
    }

    // MARK: - Actions & helpers

    private func start(palette: BrandPalette) {
        guard let presetID = selectedPresetID, let preset = model.preset(id: presetID), !files.isEmpty else { return }
        let id = model.convert(inputs: files, preset: preset)
        jobID = id
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            phase = .converting
        }
    }

    private func ensureSelectionValid() {
        let available = model.availablePresets(for: files)
        if let selectedPresetID, available.contains(where: { $0.id == selectedPresetID }) {
            return
        }
        selectedPresetID = available.first?.id
    }

    private func groupedPresets(_ presets: [Preset]) -> [(FormatCategory, [Preset])] {
        var map: [FormatCategory: [Preset]] = [:]
        for preset in presets {
            let category: FormatCategory
            if preset.isSameAsSource {
                category = .image
            } else if preset.action == .mergePDF {
                category = .pdf
            } else {
                category = FormatRegistry.format(id: preset.targetFormat)?.category ?? .image
            }
            map[category, default: []].append(preset)
        }
        return FormatCategory.allCases.compactMap { category in
            guard let list = map[category], !list.isEmpty else { return nil }
            return (category, list)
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

// MARK: - Result

struct ResultView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismissSheet
    let job: ConversionJob

    @State private var previewURL: URL?
    @State private var savedPaths: Set<String> = []
    @State private var savingPath: String?

    var body: some View {
        let palette = BrandPalette(hex: model.settings.accentHex)
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header(palette: palette)

                    ForEach(job.outputs, id: \.self) { url in
                        outputCard(url: url, palette: palette)
                    }

                    if !job.skipped.isEmpty {
                        Text(String(format: String(localized: "ios.skipped"), job.skipped.count))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    if !job.failures.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(job.failures, id: \.self) { failure in
                                Text(failure)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(Color(hex: "#D9534F"))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color(hex: "#D9534F").opacity(0.08))
                        )
                    }

                    Label(String(localized: "ios.saved_hint"), systemImage: "folder")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
            }
            .background(PlatformColors.windowBackground)
            .navigationTitle(String(localized: "result.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "result.done")) {
                        dismissSheet()
                    }
                    .fontWeight(.semibold)
                }
            }
            .quickLookPreview($previewURL)
        }
        .tint(palette.base)
    }

    private func header(palette: BrandPalette) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(Color(hex: "#1D9E75").opacity(0.14))
                    .frame(width: 66, height: 66)
                Image(systemName: "checkmark")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color(hex: "#1D9E75"))
            }
            Text(String(localized: "result.success_title"))
                .font(.system(size: 21, weight: .bold, design: .rounded))
            Text(String(format: String(localized: "result.success_subtitle"), job.outputs.count, job.presetName))
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
        }
        .padding(.top, 6)
    }

    private func outputCard(url: URL, palette: BrandPalette) -> some View {
        HStack(spacing: 11) {
            ThumbnailView(url: url, size: 50, cornerRadius: 12)

            VStack(alignment: .leading, spacing: 3) {
                Text(url.lastPathComponent)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: 5) {
                    if let size = Formatting.fileSize(of: url) {
                        Text(size)
                    }
                    Text("·")
                    Text(url.pathExtension.uppercased())
                        .foregroundStyle(palette.base)
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            Button {
                previewURL = url
            } label: {
                Image(systemName: "eye")
                    .font(.system(size: 12.5, weight: .semibold))
            }
            .brandIconButton()

            ShareLink(item: url) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 12.5, weight: .semibold))
            }
            .brandIconButton()

            if PhotoSaver.canSave(url) {
                Button {
                    save(url)
                } label: {
                    if savingPath == url.path {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: savedPaths.contains(url.path) ? "checkmark.circle.fill" : "square.and.arrow.down")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(savedPaths.contains(url.path) ? Color(hex: "#1D9E75") : palette.base)
                    }
                }
                .brandIconButton()
                .disabled(savingPath != nil)
            }
        }
        .cardSurface(cornerRadius: 16, padding: 10)
    }

    private func save(_ url: URL) {
        savingPath = url.path
        Task {
            let ok = await PhotoSaver.save(url)
            savingPath = nil
            if ok {
                savedPaths.insert(url.path)
                model.showToast(String(localized: "result.saved_photos"))
            } else {
                model.showToast(String(localized: "result.save_failed"), isError: true)
            }
        }
    }
}
#endif
