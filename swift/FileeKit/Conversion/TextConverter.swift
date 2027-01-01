import Foundation
#if canImport(AppKit)
import AppKit
#else
import UIKit
#endif

/// Text, Markdown, HTML and RTF conversions using Foundation's document readers.
public enum TextConverter {
    public static func plainText(from url: URL) throws -> String {
        let ext = url.pathExtension.lowercased()
        if ext == "html" || ext == "htm" || ext == "rtf" {
            return try attributedString(from: url).string
        }
        return try readTextFile(url)
    }

    public static func readTextFile(_ url: URL) throws -> String {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw ConversionError.unreadableFile(url.lastPathComponent)
        }
        for encoding in [String.Encoding.utf8, .utf16, .utf16LittleEndian, .utf16BigEndian, .isoLatin1, .windowsCP1252] {
            if let text = String(data: data, encoding: encoding) {
                return text
            }
        }
        return String(decoding: data, as: UTF8.self)
    }

    public static func attributedString(from url: URL) throws -> NSAttributedString {
        let ext = url.pathExtension.lowercased()
        if ext == "html" || ext == "htm" {
            let data = try Data(contentsOf: url)
            let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
                .documentType: NSAttributedString.DocumentType.html,
                .characterEncoding: String.Encoding.utf8.rawValue,
            ]
            if let attributed = try? NSAttributedString(data: data, options: options, documentAttributes: nil) {
                return attributed
            }
            // Fallback: strip tags.
            let raw = try readTextFile(url)
            return NSAttributedString(string: stripHTML(raw))
        }
        if ext == "rtf" {
            let data = try Data(contentsOf: url)
            let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
                .documentType: NSAttributedString.DocumentType.rtf,
            ]
            if let attributed = try? NSAttributedString(data: data, options: options, documentAttributes: nil) {
                return attributed
            }
        }
        let text = try readTextFile(url)
        return NSAttributedString(string: text)
    }

    public static func convert(input: URL, formatID: String, to output: URL) throws {
        let ext = input.pathExtension.lowercased()

        switch formatID {
        case "pdf":
            let text = try plainText(from: input)
            try? FileManager.default.removeItem(at: output)
            try PDFConverter.textToPDF(text: text, to: output)

        case "txt":
            let text = try plainText(from: input)
            try text.write(to: output, atomically: true, encoding: .utf8)

        case "md":
            let text: String
            if ext == "txt" || ext == "md" || ext == "markdown" {
                text = try readTextFile(input)
            } else {
                text = try plainText(from: input)
            }
            try text.write(to: output, atomically: true, encoding: .utf8)

        case "html":
            let text = try plainText(from: input)
            let html = htmlDocument(fromPlainText: text)
            try html.write(to: output, atomically: true, encoding: .utf8)

        case "rtf":
            let attributed: NSAttributedString
            if ext == "html" || ext == "htm" || ext == "rtf" {
                attributed = try attributedString(from: input)
            } else {
                let text = try readTextFile(input)
                let font = platformFont(size: 12)
                attributed = NSAttributedString(string: text, attributes: [.font: font])
            }
            let range = NSRange(location: 0, length: attributed.length)
            let data = try attributed.data(
                from: range,
                documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
            )
            try data.write(to: output, options: .atomic)

        default:
            throw ConversionError.unsupportedFormat(formatID)
        }
    }

    private static func platformFont(size: CGFloat) -> PlatformFont {
        #if canImport(AppKit)
        return NSFont.systemFont(ofSize: size)
        #else
        return UIFont.systemFont(ofSize: size)
        #endif
    }

    private static func htmlDocument(fromPlainText text: String) -> String {
        let escaped = escapeHTML(text)
        let body = escaped.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\n", with: "<br>\n")
        return """
        <!DOCTYPE html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>Document</title>
        <style>
        body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif; line-height: 1.6; margin: 2rem auto; max-width: 46rem; padding: 0 1rem; color: #1d1d1f; }
        </style>
        </head>
        <body>
        <p>\(body)</p>
        </body>
        </html>
        """
    }

    private static func escapeHTML(_ text: String) -> String {
        var result = text
        result = result.replacingOccurrences(of: "&", with: "&amp;")
        result = result.replacingOccurrences(of: "<", with: "&lt;")
        result = result.replacingOccurrences(of: ">", with: "&gt;")
        result = result.replacingOccurrences(of: "\"", with: "&quot;")
        return result
    }

    private static func stripHTML(_ html: String) -> String {
        var text = html
        if let regex = try? NSRegularExpression(pattern: "<(script|style)[^>]*>[\\s\\S]*?</\\1>", options: [.caseInsensitive]) {
            text = regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "")
        }
        if let regex = try? NSRegularExpression(pattern: "<[^>]+>", options: []) {
            text = regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "")
        }
        text = text.replacingOccurrences(of: "&nbsp;", with: " ")
        text = text.replacingOccurrences(of: "&amp;", with: "&")
        text = text.replacingOccurrences(of: "&lt;", with: "<")
        text = text.replacingOccurrences(of: "&gt;", with: ">")
        text = text.replacingOccurrences(of: "&quot;", with: "\"")
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
