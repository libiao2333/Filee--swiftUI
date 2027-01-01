#if os(macOS)
import SwiftUI
import FileeKit

/// Active conversion task row shown on Home while a job runs.
struct JobRow: View {
    let job: ConversionJob
    let palette: BrandPalette
    var onCancel: () -> Void
    var onOpen: (URL) -> Void
    var onReveal: (URL) -> Void

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(palette.soft)
                Image(systemName: job.preset.icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.base)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(job.presetName)
                        .font(.system(size: 13, weight: .semibold))
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text(String(format: String(localized: "home.files_count"), job.inputs.count))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(statusText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: job.progress)
                    .progressViewStyle(.linear)
                    .tint(palette.base)
            }

            if job.isActive {
                Button {
                    onCancel()
                } label: {
                    Image(systemName: "xmark")
                }
                .brandIconButton()
                .help(String(localized: "job.cancel"))
            } else if job.state == .succeeded, let first = job.outputs.first {
                Button {
                    onOpen(first)
                } label: {
                    Image(systemName: "arrow.up.forward.app")
                }
                .brandIconButton()
                .help(String(localized: "history.open"))
                Button {
                    onReveal(first)
                } label: {
                    Image(systemName: "folder")
                }
                .brandIconButton()
                .help(String(localized: "history.reveal"))
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
    }

    private var statusText: String {
        switch job.state {
        case .queued:
            return String(localized: "job.queued")
        case .running:
            return "\(Int((job.progress * 100).rounded()))%"
        case .succeeded:
            return String(format: String(localized: "job.done_count"), job.outputs.count)
        case .failed:
            return String(localized: "history.failed")
        case .cancelled:
            return String(localized: "job.cancelled")
        }
    }
}
#endif
