import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Generates Filee's app icon PNGs (macOS + iOS) and FileeIcon.icns using CoreGraphics.
/// Run from anywhere: `swift Scripts/GenerateAssets.swift`

private let lightColor = CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [0.627, 0.600, 0.949, 1])!
private let baseColor = CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [0.498, 0.467, 0.867, 1])!
private let deepColor = CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [0.427, 0.396, 0.804, 1])!
private let innerColor = CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [0.659, 0.635, 0.953, 1])!

private enum IconStyle {
    case mac
    case ios
}

private func makeIcon(size: CGFloat, style: IconStyle) -> CGImage {
    let pixelSize = Int(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo: CGBitmapInfo = style == .ios
        ? CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue)
        : CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
    guard let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: bitmapInfo.rawValue
    ) else {
        fatalError("Unable to create bitmap context")
    }

    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let gradientColors = [lightColor, baseColor, deepColor] as CFArray
    let gradient = CGGradient(colorsSpace: colorSpace, colors: gradientColors, locations: [0, 0.55, 1])!

    if style == .mac {
        // White canvas + rounded purple squircle
        ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 1])!)
        ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

        let inset = size * 0.082
        let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
        let radius = size * 0.190
        let rounded = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.addPath(rounded)
        ctx.clip()
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: rect.minX, y: rect.maxY),
            end: CGPoint(x: rect.maxX, y: rect.minY),
            options: []
        )
        // Soft decorative glow bands
        drawSoftBand(ctx: ctx, center: CGPoint(x: rect.maxX * 0.92, y: rect.maxY * 0.92), radius: size * 0.36, alpha: 0.08)
        drawSoftBand(ctx: ctx, center: CGPoint(x: rect.minX + size * 0.06, y: rect.minY + size * 0.10), radius: size * 0.30, alpha: 0.06)
    } else {
        // Full-bleed purple gradient for iOS
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: 0, y: size),
            end: CGPoint(x: size, y: 0),
            options: []
        )
        drawSoftBand(ctx: ctx, center: CGPoint(x: size * 0.90, y: size * 0.86), radius: size * 0.48, alpha: 0.07)
        drawSoftBand(ctx: ctx, center: CGPoint(x: size * 0.08, y: size * 0.18), radius: size * 0.40, alpha: 0.05)
    }

    // Donut / radial menu
    let scale: CGFloat = style == .mac ? 0.87 : 1.0
    let center = CGPoint(x: size / 2, y: size / 2)
    let outerR = size * 0.295 * scale
    let innerR = size * 0.160 * scale
    let centerR = size * 0.148 * scale
    let coreR = size * 0.086 * scale
    let gapAngle = CGFloat(0.072)
    let segments = 6

    // White ring segments with a soft drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.008),
        blur: size * 0.028,
        color: CGColor(colorSpace: colorSpace, components: [0.12, 0.10, 0.30, 0.22])!
    )
    ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 1])!)
    for index in 0..<segments {
        let start = CGFloat(index) * (2 * .pi / CGFloat(segments)) + gapAngle / 2 + .pi / 2
        let end = CGFloat(index + 1) * (2 * .pi / CGFloat(segments)) - gapAngle / 2 + .pi / 2
        let path = CGMutablePath()
        path.addArc(center: center, radius: outerR, startAngle: start, endAngle: end, clockwise: false)
        path.addArc(center: center, radius: innerR, startAngle: end, endAngle: start, clockwise: true)
        path.closeSubpath()
        ctx.addPath(path)
        ctx.fillPath()
    }
    ctx.restoreGState()

    // Center purple disc
    let discColors = [baseColor, deepColor] as CFArray
    let discGradient = CGGradient(colorsSpace: colorSpace, colors: discColors, locations: [0, 1])!
    ctx.saveGState()
    ctx.addArc(center: center, radius: centerR, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
    ctx.clip()
    ctx.drawLinearGradient(
        discGradient,
        start: CGPoint(x: center.x, y: center.y + centerR),
        end: CGPoint(x: center.x, y: center.y - centerR),
        options: []
    )
    ctx.restoreGState()

    // Inner lighter circle
    ctx.setFillColor(innerColor)
    ctx.fillEllipse(in: CGRect(
        x: center.x - coreR,
        y: center.y - coreR,
        width: coreR * 2,
        height: coreR * 2
    ))

    guard let image = ctx.makeImage() else {
        fatalError("Unable to create icon image")
    }
    return image
}

private func drawSoftBand(ctx: CGContext, center: CGPoint, radius: CGFloat, alpha: CGFloat) {
    let colors = [
        CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [1, 1, 1, alpha])!,
        CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [1, 1, 1, 0])!
    ] as CFArray
    guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else { return }
    ctx.drawRadialGradient(
        gradient,
        startCenter: center,
        startRadius: 0,
        endCenter: center,
        endRadius: radius,
        options: []
    )
}

private func writePNG(_ image: CGImage, to url: URL) {
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("Unable to create PNG destination at \(url.path)")
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else {
        fatalError("Unable to write PNG at \(url.path)")
    }
}

let scriptURL = URL(fileURLWithPath: #filePath)
let root = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
let appIconDir = root.appendingPathComponent("Filee/Resources/Assets.xcassets/AppIcon.appiconset", isDirectory: true)
let generatedDir = root.appendingPathComponent("build/Generated", isDirectory: true)
let iconsetDir = generatedDir.appendingPathComponent("FileeIcon.iconset", isDirectory: true)

try? FileManager.default.removeItem(at: iconsetDir)
try? FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

let macSizes: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, pixelSize) in macSizes {
    let image = makeIcon(size: CGFloat(pixelSize), style: .mac)
    writePNG(image, to: appIconDir.appendingPathComponent(name))
    writePNG(image, to: iconsetDir.appendingPathComponent(name))
}

let iosImage = makeIcon(size: 1024, style: .ios)
writePNG(iosImage, to: appIconDir.appendingPathComponent("ios-1024.png"))

// Build FileeIcon.icns
let icnsURL = generatedDir.appendingPathComponent("FileeIcon.icns")
try? FileManager.default.removeItem(at: icnsURL)
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconsetDir.path, "-o", icnsURL.path]
try iconutil.run()
iconutil.waitUntilExit()
if iconutil.terminationStatus != 0 {
    fatalError("iconutil failed with status \(iconutil.terminationStatus)")
}

print("Generated app icon assets at \(appIconDir.path)")
print("Generated \(icnsURL.path)")
