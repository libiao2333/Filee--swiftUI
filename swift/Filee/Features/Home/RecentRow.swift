import SwiftUI
import FileeKit

/// One row in "Recent conversions" / History.
struct RecentRow: View {
    let entry: HistoryEntry
    let outputs: [URL]
    var palette: BrandPalette
    var onOpen: (URL) -> Void
    var onReveal: (URL) -> Void
    var onRemove: () -> Void

    private var title: String {
        if let first = outputs.first {
            return first.lastPathComponent
        }
        return entry.sourceNames.first ?? entry.presetName
    }

    private var sourceSummary: String {
        if entry.sourceNames.count <= 1 {
            return entry.sourceNames.first ?? ""
        }
        return String(format: String(localized: "home.files_count"), entry.sourceNames.count)
    }

    var body: some View {
        HStack(spacing: 12) {
            ThumbnailView(url: outputs.first, size: 44, cornerRadius: 10)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: 5) {
                    if entry.success {
                        Text(entry.presetName)
                            .foregroundStyle(palette.base)
                        Text("·")
                        Text(Formatting.relativeDate(entry.date))
                        if let size = outputs.first.flatMap({ Formatting.fileSize(of: $0) }) {
                            Text("·")
                            Text(size)
                        }
                        if entry.skippedCount > 0 {
                            Text("·")
                            Text(String(format: String(localized: "history.skipped"), entry.skippedCount))
                        }
                    } else {
                        Text(String(localized: "history.failed"))
                            .foregroundStyle(Color(hex: "#D9534F"))
                        if let message = entry.message, !message.isEmpty {
                            Text("·")
                            Text(message).lineLimit(1)
                        }
                    }
                }
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }

            Spacer(minLength: 8)

            if entry.success, let first = outputs.first {
                Button {
                    onOpen(first)
                } label: {
                    Image(systemName: "arrow.up.forward.app")
                }
                .brandIconButton()
                .help(String(localized: "history.open"))

                #if os(macOS)
                Button {
                    onReveal(first)
                } label: {
                    Image(systemName: "folder")
                }
                .brandIconButton()
                .help(String(localized: "history.reveal"))
                #else
                ShareLink(item: first) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Color.primary.opacity(0.06)))
                }
                #endif
            }

            Menu {
                if entry.success, let first = outputs.first {
                    Button {
                        onOpen(first)
                    } label: {
                        Label(String(localized: "history.open"), systemImage: "arrow.up.forward.app")
                    }
                    #if os(macOS)
                    Button {
                        onReveal(first)
                    } label: {
                        Label(String(localized: "history.reveal"), systemImage: "folder")
                    }
                    #endif
                }
                Divider()
                Button(role: .destructive) {
                    onRemove()
                } label: {
                    Label(String(localized: "history.remove"), systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .contentShape(Rectangle())
    }
}
