import Foundation
import CoreGraphics
import CoreText
import PDFKit
import ImageIO

/// PDF work on top of CoreGraphics, CoreText and PDFKit.
public enum PDFConverter {
    private static let fm = FileManager.default

    // MARK: - Images → PDF

    public static func imagesToPDF(inputs: [URL], to output: URL) throws {
        var mediaBox = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
        guard let consumer = CGDataConsumer(url: output as CFURL) else {
            throw ConversionError.conversionFailed("Cannot create \(output.lastPathComponent)")
        }
        guard let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            throw ConversionError.conversionFailed("Cannot open PDF context")
        }

        for input in inputs {
            let image = try ImageConverter.loadCGImage(from: input)
            let pageRect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
            var box = pageRect
            let boxData = Data(bytes: &box, count: MemoryLayout<CGRect>.size)
            let pageInfo: [CFString: Any] = [kCGPDFContextMediaBox: boxData]
            ctx.beginPDFPage(pageInfo as CFDictionary)
            ctx.draw(image, in: pageRect)
            ctx.endPDFPage()
        }
        ctx.closePDF()
    }

    // MARK: - PDF → Images

    public static func pageCount(of url: URL) -> Int {
        guard let doc = CGPDFDocument(url as CFURL) else { return 0 }
        return doc.numberOfPages
    }

    public static func pdfToImages(
        input: URL,
        formatID: String,
        quality: Double?,
        outputDirectory: URL,
        baseName: String,
        sourceURL: URL,
        settings: AppSettings,
        reserved: inout Set<String>,
        progress: (Double) -> Void = { _ in }
    ) throws -> [URL] {
        guard let document = CGPDFDocument(input as CFURL) else {
            throw ConversionError.unreadableFile(input.lastPathComponent)
        }
        let total = document.numberOfPages
        guard total > 0 else { throw ConversionError.unreadableFile(input.lastPathComponent) }
        guard let format = FormatRegistry.format(id: formatID) else {
            throw ConversionError.unsupportedFormat(formatID)
        }
        let ext = format.primaryExtension

        if total == 1 {
            guard let output = OutputPathResolver.resolve(
                directory: outputDirectory,
                baseName: baseName,
                fileExtension: ext,
                source: sourceURL,
                settings: settings,
                reserved: &reserved
            ) else {
                return []
            }
            let image = try renderPage(document, index: 1)
            try ImageConverter.write(image, to: output, formatID: formatID, quality: quality)
            progress(1)
            return [output]
        }

        // Multi-page: pick a base prefix that is free for every page.
        let sourcePath = sourceURL.standardizedFileURL.path
        var index = 1
        var outputs: [URL] = []
        while index < 10_000 {
            let base = index == 1 ? baseName : "\(baseName) (\(index))"
            let urls = (1...total).map { page in
                outputDirectory.appendingPathComponent("\(base)-\(page).\(ext)")
            }
            let clash = urls.contains { url in
                let path = url.standardizedFileURL.path
                return fm.fileExists(atPath: path) || reserved.contains(path) || path == sourcePath
            }
            if !clash {
                urls.forEach { reserved.insert($0.standardizedFileURL.path) }
                for (offset, url) in urls.enumerated() {
                    try Task.checkCancellation()
                    let image = try renderPage(document, index: offset + 1)
                    try ImageConverter.write(image, to: url, formatID: formatID, quality: quality)
                    outputs.append(url)
                    progress(Double(offset + 1) / Double(total))
                }
                return outputs
            }
            if settings.conflictPolicy == .skip && index == 1 {
                return []
            }
            index += 1
        }
        return outputs
    }

    /// Renders one page (1-based) at 2× (144 dpi) with rotation applied and a white background.
    public static func renderPage(_ document: CGPDFDocument, index: Int, scale: CGFloat = 2.0) throws -> CGImage {
        guard let page = document.page(at: index) else {
            throw ConversionError.conversionFailed("Missing PDF page \(index)")
        }
        let box = page.getBoxRect(.mediaBox)
        let width = max(1, Int((box.width * scale).rounded()))
        let height = max(1, Int((box.height * scale).rounded()))
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw ConversionError.conversionFailed("Cannot render PDF page")
        }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let target = CGRect(x: 0, y: 0, width: width, height: height)
        let transform = page.getDrawingTransform(.mediaBox, rect: target, rotate: 0, preserveAspectRatio: true)
        ctx.concatenate(transform)
        ctx.drawPDFPage(page)
        guard let image = ctx.makeImage() else {
            throw ConversionError.conversionFailed("Cannot render PDF page")
        }
        return image
    }

    // MARK: - Merge / Text

    public static func mergePDFs(inputs: [URL], to output: URL) throws {
        let merged = PDFDocument()
        for input in inputs {
            guard let document = PDFDocument(url: input) else {
                throw ConversionError.unreadableFile(input.lastPathComponent)
            }
            for index in 0..<document.pageCount {
                guard let page = document.page(at: index) else { continue }
                merged.insert(page, at: merged.pageCount)
            }
        }
        guard merged.pageCount > 0 else {
            throw ConversionError.conversionFailed("Nothing to merge")
        }
        guard merged.write(to: output) else {
            throw ConversionError.conversionFailed("Could not write \(output.lastPathComponent)")
        }
    }

    public static func pdfToText(input: URL) throws -> String {
        guard let document = PDFDocument(url: input) else {
            throw ConversionError.unreadableFile(input.lastPathComponent)
        }
        return document.string ?? ""
    }

    // MARK: - Text → PDF

    public static func textToPDF(text: String, to output: URL) throws {
        let pageSize = CGSize(width: 595.2, height: 841.8) // A4
        let margin: CGFloat = 54
        let textRect = CGRect(
            x: margin,
            y: margin,
            width: pageSize.width - margin * 2,
            height: pageSize.height - margin * 2
        )
        var mediaBox = CGRect(origin: .zero, size: pageSize)
        guard let consumer = CGDataConsumer(url: output as CFURL) else {
            throw ConversionError.conversionFailed("Cannot create \(output.lastPathComponent)")
        }
        guard let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            throw ConversionError.conversionFailed("Cannot open PDF context")
        }

        let font = CTFontCreateUIFontForLanguage(.system, 11, nil)
            ?? CTFontCreateWithName("Helvetica" as CFString, 11, nil)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0.12, alpha: 1),
        ]
        let body = text.isEmpty ? " " : text
        let attributed = NSAttributedString(string: body, attributes: attributes)
        let framesetter = CTFramesetterCreateWithAttributedString(attributed)

        let total = attributed.length
        var current = 0
        var pages = 0
        let path = CGPath(rect: textRect, transform: nil)
        while current < total && pages < 5000 {
            ctx.beginPDFPage(nil)
            let frame = CTFramesetterCreateFrame(
                framesetter,
                CFRange(location: current, length: 0),
                path,
                nil
            )
            CTFrameDraw(frame, ctx)
            let visible = CTFrameGetVisibleStringRange(frame)
            ctx.endPDFPage()
            pages += 1
            current += max(visible.length, 1)
        }
        ctx.closePDF()
    }
}
