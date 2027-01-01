import SwiftUI
import AppKit
import ImageIO
import UniformTypeIdentifiers

/// 660×420 DMG background artwork rendered with SwiftUI (Liquid Glass style, brand purple).
/// Icon slots are centered at (168, 200) and (492, 200) to match Finder icon positions.
struct DMGBackgroundView: View {
    private let canvas = CGSize(width: 660, height: 420)

    private let purple = Color(red: 0.498, green: 0.467, blue: 0.867)
    private let purpleDeep = Color(red: 0.380, green: 0.353, blue: 0.690)
    private let ink = Color(red: 0.149, green: 0.141, blue: 0.227)
    private let inkSoft = Color(red: 0.357, green: 0.345, blue: 0.459)

    var body: some View {
        ZStack {
            backdrop
            slots
            arrowGuide
            titleBlock
            hintPill
        }
        .frame(width: canvas.width, height: canvas.height)
        .clipped()
    }

    // MARK: - Backdrop

    private var backdrop: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.973, green: 0.965, blue: 1.0),
                    Color(red: 0.925, green: 0.910, blue: 0.984)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [purple.opacity(0.24), .clear],
                center: UnitPoint(x: 0.16, y: 0.10),
                startRadius: 0,
                endRadius: 320
            )

            RadialGradient(
                colors: [Color(red: 0.604, green: 0.576, blue: 0.941).opacity(0.18), .clear],
                center: UnitPoint(x: 0.88, y: 0.88),
                startRadius: 0,
                endRadius: 300
            )

            // Decorative brand rings (echoing the iOS hero card)
            Circle()
                .strokeBorder(Color.white.opacity(0.55), lineWidth: 26)
                .frame(width: 250, height: 250)
                .position(x: 598, y: 30)
            Circle()
                .strokeBorder(purple.opacity(0.10), lineWidth: 18)
                .frame(width: 180, height: 180)
                .position(x: 614, y: 46)
            Circle()
                .strokeBorder(Color.white.opacity(0.45), lineWidth: 18)
                .frame(width: 170, height: 170)
                .position(x: 42, y: 402)
        }
    }

    // MARK: - Glass slots

    private var slots: some View {
        ZStack {
            slot(center: CGPoint(x: 168, y: 200))
            slot(center: CGPoint(x: 492, y: 200))
        }
    }

    private func slot(center: CGPoint) -> some View {
        RoundedRectangle(cornerRadius: 36, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color.white.opacity(0.78), Color.white.opacity(0.30)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: 152, height: 152)
            .overlay(
                RoundedRectangle(cornerRadius: 36, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.98), Color.white.opacity(0.38)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.6
                    )
            )
            .overlay(
                // Inner top highlight for a glass rim
                RoundedRectangle(cornerRadius: 36, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.55), lineWidth: 0.8)
                    .padding(5)
            )
            .shadow(color: purple.opacity(0.18), radius: 22, x: 0, y: 10)
            .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
            .position(center)
    }

    // MARK: - Drag guide arrow

    private var arrowGuide: some View {
        ZStack {
            // Dashed trail
            Path { path in
                path.move(to: CGPoint(x: 262, y: 200))
                path.addLine(to: CGPoint(x: 396, y: 200))
            }
            .stroke(
                purple.opacity(0.38),
                style: StrokeStyle(lineWidth: 2.6, lineCap: .round, dash: [2, 9])
            )

            // Solid gradient arrow
            GuideArrowShape()
                .stroke(
                    LinearGradient(
                        colors: [purple, purpleDeep],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round)
                )
                .frame(width: 136, height: 36)
                .position(x: 329, y: 200)
                .shadow(color: purple.opacity(0.35), radius: 8, x: 0, y: 3)

            // Small glass dots along the trail
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(Color.white)
                    .frame(width: 7, height: 7)
                    .overlay(Circle().strokeBorder(purple.opacity(0.35), lineWidth: 1))
                    .shadow(color: purple.opacity(0.25), radius: 3, x: 0, y: 1)
                    .position(x: CGFloat(278 + index * 34), y: 176)
            }
        }
    }

    // MARK: - Title

    private var titleBlock: some View {
        VStack(spacing: 6) {
            Text("安装 Filee")
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .foregroundStyle(ink)
            Text("将左侧的 Filee 拖到右侧「应用程序」文件夹")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(inkSoft)
        }
        .position(x: 330, y: 68)
    }

    // MARK: - Hint pill

    private var hintPill: some View {
        HStack(spacing: 7) {
            Image(systemName: "hand.draw.fill")
                .font(.system(size: 12, weight: .semibold))
            Text("拖拽 Filee 到「应用程序」即可完成安装")
                .font(.system(size: 12.5, weight: .semibold))
        }
        .foregroundStyle(Color(red: 0.294, green: 0.267, blue: 0.627))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.86), Color.white.opacity(0.58)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.white.opacity(0.95), lineWidth: 1.2)
        )
        .shadow(color: purple.opacity(0.16), radius: 14, x: 0, y: 5)
        .position(x: 330, y: 358)
    }
}

private struct GuideArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let midY = rect.midY
        path.move(to: CGPoint(x: rect.minX, y: midY))
        path.addLine(to: CGPoint(x: rect.maxX - 16, y: midY))
        path.move(to: CGPoint(x: rect.maxX - 22, y: midY - 12))
        path.addLine(to: CGPoint(x: rect.maxX, y: midY))
        path.addLine(to: CGPoint(x: rect.maxX - 22, y: midY + 12))
        return path
    }
}

@main
struct RenderDMGBackground {
    @MainActor
    static func main() {
        let args = CommandLine.arguments
        let outputPath = args.count > 1 ? args[1] : "background.png"
        let renderer = ImageRenderer(content: DMGBackgroundView())
        // Finder draws icon-view background pictures at 1 image pixel = 1 point,
        // so render at 660×420 (not @2x) to match the 660×420 window exactly.
        renderer.scale = 1
        renderer.proposedSize = ProposedViewSize(width: 660, height: 420)
        guard let cgImage = renderer.cgImage else {
            fputs("Failed to render DMG background\n", stderr)
            exit(1)
        }
        let url = URL(fileURLWithPath: outputPath)
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        guard let dest = CGImageDestinationCreateWithURL(
            url as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            fputs("Failed to create PNG destination\n", stderr)
            exit(1)
        }
        CGImageDestinationAddImage(dest, cgImage, nil)
        guard CGImageDestinationFinalize(dest) else {
            fputs("Failed to write PNG\n", stderr)
            exit(1)
        }
        print("Rendered \(url.path)")
    }
}
