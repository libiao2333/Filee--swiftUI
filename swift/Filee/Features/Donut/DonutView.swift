import SwiftUI
import FileeKit

/// The circular format menu. Used both inside the cursor panel and as a live preview in settings.
struct DonutView: View {
    let slices: [DonutSlice]
    let profileName: String
    let face: DonutFace
    let palette: BrandPalette

    var outerRadius: CGFloat = 150
    var holeRatio: CGFloat = 0.42
    var opacity: Double = 0.96
    var showCaptions: Bool = true
    var filesCount: Int = 0
    var hoveredIndex: Int? = nil
    var phase: DonutPhase = .browsing
    var interactive: Bool = false
    var onFlip: (() -> Void)? = nil
    var onHoverChange: ((Int?) -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @State private var previewHover: Int? = nil

    private var effectiveHover: Int? {
        interactive ? previewHover : hoveredIndex
    }

    private var diameter: CGFloat { outerRadius * 2 + 48 }

    var body: some View {
        GeometryReader { geo in
            donutContent(in: geo.size)
        }
        .frame(width: diameter, height: diameter)
    }

    private func donutContent(in size: CGSize) -> some View {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let layout = DonutLayout(
            sliceCount: max(slices.count, 1),
            outerRadius: outerRadius,
            holeRatio: holeRatio,
            center: center
        )
        return ZStack {
            glowLayer
            slicesLayer(layout: layout)
            centerHole(layout: layout)
            hintLayer(layout: layout)
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .onContinuousHover { hoverPhase in
            handleHover(hoverPhase, layout: layout)
        }
    }

    private var glowLayer: some View {
        Circle()
            .fill(palette.base.opacity(0.16))
            .frame(width: outerRadius * 1.5, height: outerRadius * 1.5)
            .blur(radius: 34)
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private func slicesLayer(layout: DonutLayout) -> some View {
        if slices.isEmpty {
            emptyRing(layout: layout)
        } else {
            ForEach(Array(slices.enumerated()), id: \.element.id) { index, slice in
                sliceView(index: index, slice: slice, layout: layout)
            }
        }
    }

    @ViewBuilder
    private func hintLayer(layout: DonutLayout) -> some View {
        if phase == .browsing,
           let hovered = effectiveHover,
           slices.indices.contains(hovered),
           slices[hovered].isAvailable {
            hintPill(for: slices[hovered])
                .position(x: layout.center.x, y: layout.center.y + outerRadius + 24)
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
        }
    }

    private func handleHover(_ hoverPhase: HoverPhase, layout: DonutLayout) {
        guard interactive, phase == .browsing else { return }
        switch hoverPhase {
        case .active(let location):
            let hit = layout.hitTest(location)
            let newHover: Int?
            if case .slice(let index) = hit, slices.indices.contains(index), slices[index].isAvailable {
                newHover = index
            } else {
                newHover = nil
            }
            if newHover != previewHover {
                withAnimation(.spring(response: 0.26, dampingFraction: 0.75)) {
                    previewHover = newHover
                }
                onHoverChange?(newHover)
            }
        case .ended:
            if previewHover != nil {
                withAnimation(.spring(response: 0.26, dampingFraction: 0.75)) {
                    previewHover = nil
                }
                onHoverChange?(nil)
            }
        }
    }

    // MARK: - Slices

    private func sliceView(index: Int, slice: DonutSlice, layout: DonutLayout) -> some View {
        let isHovered = phase == .browsing && effectiveHover == index && slice.isAvailable
        let disabled = !slice.isAvailable
        let shape = SliceShape(path: layout.path(index: index))
        let offset = layout.outwardOffset(index: index, distance: isHovered ? 7 : 0)
        let labelPoint = layout.labelPoint(index: index)
        let shadowColor: Color = isHovered ? palette.glow : Color.black.opacity(colorScheme == .dark ? 0.32 : 0.14)
        let shadowRadius: CGFloat = isHovered ? 16 : 10
        let shadowY: CGFloat = isHovered ? 6 : 4
        let strokeColor: Color = isHovered ? Color.clear : Color.primary.opacity(0.07)

        return ZStack {
            shape
                .fill(sliceFill(isHovered: isHovered, disabled: disabled))
                .overlay(shape.stroke(strokeColor, lineWidth: 0.8))
                .shadow(color: shadowColor, radius: shadowRadius, x: 0, y: shadowY)

            sliceLabel(slice: slice, isHovered: isHovered, disabled: disabled)
                .position(labelPoint)
        }
        .offset(offset)
        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: isHovered)
        .animation(.spring(response: 0.34, dampingFraction: 0.78), value: slices.count)
        .animation(.easeInOut(duration: 0.18), value: face)
    }

    private func sliceFill(isHovered: Bool, disabled: Bool) -> AnyShapeStyle {
        if isHovered {
            return AnyShapeStyle(palette.gradient)
        }
        let base: Color = colorScheme == .dark
            ? Color(white: 0.17)
            : Color.white
        let fillOpacity = disabled ? opacity * 0.55 : opacity
        return AnyShapeStyle(base.opacity(fillOpacity))
    }

    @ViewBuilder
    private func sliceLabel(slice: DonutSlice, isHovered: Bool, disabled: Bool) -> some View {
        let count = max(slices.count, 1)
        let nameSize: CGFloat = count <= 6 ? 13 : (count <= 9 ? 12 : 10.5)
        let iconSize: CGFloat = count <= 6 ? 16 : 14
        let captionSize: CGFloat = count <= 6 ? 9.5 : 8.5
        let labelWidth = max(58, outerRadius * (count <= 6 ? 0.62 : 0.52))

        VStack(spacing: 2.5) {
            Image(systemName: slice.preset.icon)
                .font(.system(size: iconSize, weight: .semibold))
                .opacity(isHovered ? 0.95 : 0.82)
            Text(presetName(slice.preset))
                .font(.system(size: nameSize, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.68)
            if showCaptions, let caption = captionText(slice.preset) {
                Text(caption)
                    .font(.system(size: captionSize, weight: .medium))
                    .opacity(0.6)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .foregroundStyle(isHovered ? Color.white : Color.primary)
        .opacity(disabled ? 0.36 : 1)
        .frame(width: labelWidth)
        .allowsHitTesting(false)
    }

    private func presetName(_ preset: Preset) -> String {
        if let key = preset.nameKey {
            return String(localized: String.LocalizationValue(key))
        }
        return preset.name
    }

    private func captionText(_ preset: Preset) -> String? {
        if preset.captionSameFormat {
            return String(localized: "donut.same_format")
        }
        return preset.caption
    }

    // MARK: - Center hole

    @ViewBuilder
    private func centerHole(layout: DonutLayout) -> some View {
        let holeSize = layout.innerRadius * 2
        ZStack {
            holeBackground
            holeContent(size: holeSize)
        }
        .frame(width: holeSize, height: holeSize)
        .position(layout.center)
        .onTapGesture {
            guard phase == .browsing else { return }
            onFlip?()
        }
    }

    @ViewBuilder
    private var holeBackground: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Circle()
                .fill(Color.clear)
                .glassEffect(.regular.interactive(), in: Circle())
        } else {
            Circle()
                .fill(colorScheme == .dark ? Color(white: 0.12).opacity(0.94) : Color.white.opacity(0.96))
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.3 : 0.1), radius: 12, y: 4)
            Circle()
                .strokeBorder(palette.base.opacity(0.16), lineWidth: 1)
        }
    }

    @ViewBuilder
    private func holeContent(size: CGFloat) -> some View {
        switch phase {
        case .browsing:
            VStack(spacing: 2) {
                Text(profileName)
                    .font(.system(size: size * 0.13, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("\(slices.count) / \(FormatRegistry.maxSlicesPerFace)")
                    .font(.system(size: size * 0.095, weight: .medium))
                    .foregroundStyle(.secondary)
                if filesCount > 0 {
                    Text(String(format: String(localized: "donut.files_count"), filesCount))
                        .font(.system(size: size * 0.088, weight: .semibold))
                        .foregroundStyle(palette.base)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .padding(.horizontal, 8)

        case .converting(let progress):
            VStack(spacing: 4) {
                ZStack {
                    ProgressRing(progress: progress, size: size * 0.62, lineWidth: 6, palette: palette)
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(.system(size: size * 0.135, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                Text(String(localized: "donut.converting"))
                    .font(.system(size: size * 0.082, weight: .medium))
                    .foregroundStyle(.secondary)
            }

        case .finished(let success):
            VStack(spacing: 5) {
                Image(systemName: success ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.system(size: size * 0.34, weight: .semibold))
                    .foregroundStyle(success ? Color(hex: "#1D9E75") : Color(hex: "#D9534F"))
                    .symbolEffect(.bounce, value: phase)
                Text(String(localized: success ? "donut.done" : "donut.failed"))
                    .font(.system(size: size * 0.095, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func emptyRing(layout: DonutLayout) -> some View {
        Circle()
            .strokeBorder(style: StrokeStyle(lineWidth: 22, lineCap: .round, dash: [6, 8]))
            .foregroundStyle(Color.primary.opacity(0.12))
            .frame(width: (layout.outerRadius + layout.innerRadius), height: (layout.outerRadius + layout.innerRadius))
            .position(layout.center)
    }

    // MARK: - Hint pill

    private func hintPill(for slice: DonutSlice) -> some View {
        HStack(spacing: 6) {
            Image(systemName: slice.preset.icon)
                .font(.system(size: 11, weight: .semibold))
            Text(String(format: String(localized: "donut.drop_to"), presetName(slice.preset)))
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .fixedSize()
        .modifier(HintPillSurface(palette: palette))
    }
}

/// Brand-tinted glass capsule on macOS 26 / iOS 26, gradient capsule on earlier systems.
private struct HintPillSurface: ViewModifier {
    let palette: BrandPalette

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            content
                .glassEffect(.regular.tint(palette.base), in: Capsule())
                .shadow(color: palette.glow, radius: 10, y: 3)
        } else {
            content
                .background(Capsule().fill(palette.gradient))
                .shadow(color: palette.glow, radius: 10, y: 3)
        }
    }
}
