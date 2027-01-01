import SwiftUI
import FileeKit

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r, g, b, a: Double
        switch cleaned.count {
        case 8:
            r = Double((value >> 24) & 0xFF) / 255
            g = Double((value >> 16) & 0xFF) / 255
            b = Double((value >> 8) & 0xFF) / 255
            a = Double(value & 0xFF) / 255
        case 6:
            r = Double((value >> 16) & 0xFF) / 255
            g = Double((value >> 8) & 0xFF) / 255
            b = Double((value & 0xFF)) / 255
            a = 1
        default:
            r = 0.498; g = 0.467; b = 0.867; a = 1
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    func adjusted(brightness factor: Double) -> Color {
        #if os(macOS)
        let base = NSColor(self).usingColorSpace(.sRGB) ?? .systemPurple
        return Color(.sRGB,
                     red: min(1, max(0, Double(base.redComponent) * factor)),
                     green: min(1, max(0, Double(base.greenComponent) * factor)),
                     blue: min(1, max(0, Double(base.blueComponent) * factor)),
                     opacity: 1)
        #else
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return Color(.sRGB, red: min(1, max(0, Double(r) * factor)), green: min(1, max(0, Double(g) * factor)), blue: min(1, max(0, Double(b) * factor)), opacity: 1)
        #endif
    }

    func mixed(with other: Color, amount: Double) -> Color {
        #if os(macOS)
        let c1 = NSColor(self).usingColorSpace(.sRGB) ?? .systemPurple
        let c2 = NSColor(other).usingColorSpace(.sRGB) ?? .white
        let t = CGFloat(min(1, max(0, amount)))
        return Color(.sRGB,
                     red: Double(c1.redComponent * (1 - t) + c2.redComponent * t),
                     green: Double(c1.greenComponent * (1 - t) + c2.greenComponent * t),
                     blue: Double(c1.blueComponent * (1 - t) + c2.blueComponent * t),
                     opacity: 1)
        #else
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        UIColor(self).getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        UIColor(other).getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let t = CGFloat(min(1, max(0, amount)))
        return Color(.sRGB,
                     red: Double(r1 * (1 - t) + r2 * t),
                     green: Double(g1 * (1 - t) + g2 * t),
                     blue: Double(b1 * (1 - t) + b2 * t),
                     opacity: 1)
        #endif
    }
}

/// Brand accent derived from the user's chosen accent colour.
struct BrandPalette {
    let hex: String

    var base: Color { Color(hex: hex) }
    var deep: Color { base.mixed(with: .black, amount: 0.24) }
    var soft: Color { base.opacity(0.12) }
    var softer: Color { base.opacity(0.07) }
    var gradient: LinearGradient {
        LinearGradient(colors: [base, deep], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    var glow: Color { base.opacity(0.42) }
}

enum PlatformColors {
    static var windowBackground: Color {
        #if os(macOS)
        return Color(nsColor: .windowBackgroundColor)
        #else
        return Color(uiColor: .systemGroupedBackground)
        #endif
    }

    static var contentBackground: Color {
        #if os(macOS)
        return Color(nsColor: .underPageBackgroundColor)
        #else
        return Color(uiColor: .secondarySystemGroupedBackground)
        #endif
    }

    static var cardBackground: Color {
        #if os(macOS)
        return Color(nsColor: .controlBackgroundColor)
        #else
        return Color(uiColor: .secondarySystemGroupedBackground)
        #endif
    }

    static var separator: Color { Color.primary.opacity(0.08) }
}

extension AppearanceMode {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension Image {
    init(platformImage: PlatformImage) {
        #if os(macOS)
        self.init(nsImage: platformImage)
        #else
        self.init(uiImage: platformImage)
        #endif
    }
}

/// Soft brand aurora backdrop. Liquid Glass panels blur and refract these colours,
/// which makes the glass material clearly visible instead of flat grey.
struct AppBackdrop: View {
    let palette: BrandPalette
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        ZStack {
            PlatformColors.windowBackground
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let span = max(w, h)
                let dark = colorScheme == .dark
                ZStack {
                    glow(
                        color: palette.base,
                        opacity: dark ? 0.62 : 0.42,
                        diameter: span * 1.05
                    )
                    .position(x: w * (drift ? 0.24 : 0.12), y: h * (drift ? 0.22 : 0.08))

                    glow(
                        color: Color(hex: "#5B8CFF"),
                        opacity: dark ? 0.48 : 0.30,
                        diameter: span * 0.92
                    )
                    .position(x: w * (drift ? 0.88 : 0.80), y: h * (drift ? 0.36 : 0.24))

                    glow(
                        color: Color(hex: "#D27BFF"),
                        opacity: dark ? 0.38 : 0.24,
                        diameter: span * 0.85
                    )
                    .position(x: w * (drift ? 0.74 : 0.82), y: h * (drift ? 0.96 : 0.90))

                    glow(
                        color: Color(hex: "#56C8FF"),
                        opacity: dark ? 0.30 : 0.18,
                        diameter: span * 0.72
                    )
                    .position(x: w * (drift ? 0.10 : 0.18), y: h * (drift ? 0.92 : 0.98))
                }
                .frame(width: w, height: h)
            }
            GeometryReader { geo in
                Circle()
                    .strokeBorder(
                        Color.white.opacity(colorScheme == .dark ? 0.05 : 0.38),
                        lineWidth: 38
                    )
                    .frame(width: 380, height: 380)
                    .position(x: geo.size.width - 70, y: 36)
                Circle()
                    .strokeBorder(palette.base.opacity(0.12), lineWidth: 24)
                    .frame(width: 280, height: 280)
                    .position(x: geo.size.width - 120, y: 100)
            }
        }
        .ignoresSafeArea()
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 16).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }

    private func glow(color: Color, opacity: Double, diameter: CGFloat) -> some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        color.opacity(opacity),
                        color.opacity(opacity * 0.5),
                        color.opacity(0)
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: diameter * 0.5
                )
            )
            .frame(width: diameter, height: diameter)
            .blur(radius: 20)
    }
}

extension View {
    /// Card container: Liquid Glass on macOS 26 / iOS 26, classic card surface on earlier systems.
    func cardSurface(cornerRadius: CGFloat = 16, padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .modifier(CardSurfaceModifier(cornerRadius: cornerRadius))
    }
}

private struct CardSurfaceModifier: ViewModifier {
    let cornerRadius: CGFloat

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            content
                .glassEffect(
                    .regular,
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
        } else {
            content
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(PlatformColors.cardBackground)
                        .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 3)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(PlatformColors.separator, lineWidth: 0.6)
                )
        }
    }
}
