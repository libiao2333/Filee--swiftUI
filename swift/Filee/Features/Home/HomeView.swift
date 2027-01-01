#if os(macOS)
import SwiftUI
import AppKit
import UniformTypeIdentifiers
import FileeKit

/// macOS Home page: drop zone, active jobs and recent conversions.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var isDropTargeted = false
    @State private var showImporter = false
    @State private var pendingFiles: [URL] = []
    @State private var showPicker = false

    var body: some View {
        let palette = BrandPalette(hex: model.settings.accentHex)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if needsPermissionBanner {
                    permissionBanner(palette: palette)
                }
                dropZone(palette: palette)
                activeJobs(palette: palette)
                recentSection(palette: palette)
            }
            .padding(.horizontal, 32)
            .padding(.top, 26)
            .padding(.bottom, 40)
        }
        .background(AppBackdrop(palette: palette))
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.item],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result, !urls.isEmpty {
                presentPicker(for: urls)
            }
        }
        .sheet(isPresented: $showPicker) {
            FormatPickerSheet(files: pendingFiles)
                .environment(model)
        }
    }

    private var needsPermissionBanner: Bool {
        model.settings.gesturesEnabled && !model.accessibility.isTrusted
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(String(localized: "home.title"))
                .font(.system(size: 26, weight: .bold, design: .rounded))
            Text(String(localized: "app.tagline"))
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
    }

    private func permissionBanner(palette: BrandPalette) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 18))
                .foregroundStyle(palette.base)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(String(localized: "permission.title"))
                    .font(.system(size: 13.5, weight: .semibold))
                Text(String(localized: "permission.body"))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button(String(localized: "permission.request")) {
                        model.accessibility.request()
                    }
                    .brandButton(palette: palette, size: .small)
                    Button(String(localized: "permission.open_settings")) {
                        model.accessibility.openSystemSettings()
                    }
                    .brandButton(palette: palette, prominent: false, size: .small)
                }
            }
            Spacer()
        }
        .padding(14)
        .brandPanel(cornerRadius: 14, palette: palette)
    }

    private func dropZone(palette: BrandPalette) -> some View {
        let trigger = model.settings.triggerModifier
        return VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(isDropTargeted ? AnyShapeStyle(palette.gradient) : AnyShapeStyle(palette.soft))
                    .frame(width: 58, height: 58)
                Image(systemName: "arrow.up.doc.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(isDropTargeted ? Color.white : palette.base)
            }
            .scaleEffect(isDropTargeted ? 1.06 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDropTargeted)

            Text(String(localized: "home.drop_title"))
                .font(.system(size: 17, weight: .semibold, design: .rounded))

            HStack(spacing: 6) {
                Text(String(localized: "home.drop_hint_prefix"))
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                KeyCap(text: "\(trigger.symbol) \(trigger.keyName)")
                Text(String(localized: "home.drop_hint_suffix"))
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }

            Button {
                showImporter = true
            } label: {
                Label(String(localized: "home.choose_files"), systemImage: "folder")
            }
            .brandButton(palette: palette, prominent: false, size: .small)
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(isDropTargeted ? palette.soft : palette.softer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    isDropTargeted ? palette.base : palette.base.opacity(0.22),
                    style: StrokeStyle(lineWidth: isDropTargeted ? 2 : 1.2, dash: isDropTargeted ? [] : [7, 6])
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture {
            showImporter = true
        }
        .onFileDrop(isTargeted: $isDropTargeted) { urls in
            presentPicker(for: urls)
        }
    }

    @ViewBuilder
    private func activeJobs(palette: BrandPalette) -> some View {
        let active = model.queue.jobs.filter { $0.isActive }
        if !active.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: String(localized: "home.active_jobs"))
                VStack(spacing: 2) {
                    ForEach(active) { job in
                        JobRow(
                            job: job,
                            palette: palette,
                            onCancel: { model.queue.cancel(id: job.id) },
                            onOpen: { url in NSWorkspace.shared.open(url) },
                            onReveal: { url in NSWorkspace.shared.activateFileViewerSelecting([url]) }
                        )
                        if job.id != active.last?.id {
                            Divider().opacity(0.5)
                        }
                    }
                }
                .cardSurface(cornerRadius: 14, padding: 6)
            }
        }
    }

    private func recentSection(palette: BrandPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle(title: String(localized: "home.recent"))
                if !model.history.entries.isEmpty {
                    Button(String(localized: "home.clear_history")) {
                        model.history.clear()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(palette.base)
                }
            }

            if model.history.entries.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                    Text(String(localized: "home.recent_empty"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 18)
                .frame(maxWidth: .infinity, alignment: .center)
                .cardSurface(cornerRadius: 14, padding: 12)
            } else {
                VStack(spacing: 2) {
                    ForEach(model.history.entries) { entry in
                        let outputs = model.history.resolvedOutputs(for: entry)
                        RecentRow(
                            entry: entry,
                            outputs: outputs,
                            palette: palette,
                            onOpen: { url in NSWorkspace.shared.open(url) },
                            onReveal: { url in NSWorkspace.shared.activateFileViewerSelecting([url]) },
                            onRemove: { model.history.remove(id: entry.id) }
                        )
                        if entry.id != model.history.entries.last?.id {
                            Divider().opacity(0.45).padding(.leading, 66)
                        }
                    }
                }
                .cardSurface(cornerRadius: 14, padding: 6)
            }
        }
    }

    private func presentPicker(for urls: [URL]) {
        let files = urls.filter { FileManager.default.fileExists(atPath: $0.path) }
        guard !files.isEmpty else { return }
        pendingFiles = files
        showPicker = true
    }
}
#endif
