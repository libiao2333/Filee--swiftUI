import SwiftUI

/// Bridges Liquid Glass (macOS 26 / iOS 26) with classic materials on earlier systems.
extension View {
    /// Glass surface on macOS 26 / iOS 26, classic material on earlier systems.
    @ViewBuilder
    func adaptiveGlass<S: Shape>(
        in shape: S,
        tint: Color? = nil,
        interactive: Bool = false,
        fallback: Material = .regularMaterial
    ) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.glassEffect(glassStyle(tint: tint, interactive: interactive), in: shape)
        } else {
            self.background(fallback, in: shape)
        }
    }

    /// Brand-tinted panel: glass with a light brand tint on macOS 26 / iOS 26,
    /// gradient card on earlier systems.
    @ViewBuilder
    func brandPanel(cornerRadius: CGFloat = 16, palette: BrandPalette) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.glassEffect(
                .regular.tint(palette.base.opacity(0.10)),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        } else {
            self
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [palette.softer, Color.primary.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(palette.base.opacity(0.14), lineWidth: 0.8)
                )
        }
    }

    /// Standard button: Liquid Glass button on macOS 26 / iOS 26,
    /// bordered / borderedProminent button on earlier systems.
    @ViewBuilder
    func brandButton(
        palette: BrandPalette,
        prominent: Bool = true,
        size: ControlSize = .regular
    ) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            if prominent {
                self
                    .buttonStyle(.glassProminent)
                    .tint(palette.base)
                    .controlSize(size)
                    .fontWeight(.semibold)
            } else {
                self
                    .buttonStyle(.glass)
                    .tint(palette.base)
                    .controlSize(size)
                    .fontWeight(.medium)
            }
        } else {
            if prominent {
                self
                    .buttonStyle(.borderedProminent)
                    .tint(palette.base)
                    .controlSize(size)
                    .fontWeight(.semibold)
            } else {
                self
                    .buttonStyle(.bordered)
                    .tint(palette.base)
                    .controlSize(size)
                    .fontWeight(.medium)
            }
        }
    }

    /// Small circular icon button: glass on macOS 26 / iOS 26, bordered circle on earlier systems.
    @ViewBuilder
    func brandIconButton() -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self
                .buttonStyle(.glass)
                .controlSize(.small)
        } else {
            self
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .controlSize(.small)
        }
    }
}

@available(iOS 26.0, macOS 26.0, *)
private func glassStyle(tint: Color?, interactive: Bool) -> Glass {
    var glass = Glass.regular
    if let tint {
        glass = glass.tint(tint)
    }
    if interactive {
        glass = glass.interactive()
    }
    return glass
}
