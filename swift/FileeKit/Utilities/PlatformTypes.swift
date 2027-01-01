import Foundation
import CoreGraphics

#if canImport(AppKit)
import AppKit
public typealias PlatformImage = NSImage
public typealias PlatformFont = NSFont
#else
import UIKit
public typealias PlatformImage = UIImage
public typealias PlatformFont = UIFont
#endif

public extension PlatformImage {
    static func from(cgImage: CGImage) -> PlatformImage {
        #if canImport(AppKit)
        return NSImage(cgImage: cgImage, size: CGSize(width: cgImage.width, height: cgImage.height))
        #else
        return UIImage(cgImage: cgImage)
        #endif
    }
}

public enum ConversionError: LocalizedError, Equatable, Sendable {
    case unsupportedFormat(String)
    case cannotRoute(String, String)
    case unreadableFile(String)
    case conversionFailed(String)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let ext): return "Unsupported format: .\(ext)"
        case .cannotRoute(let ext, let target): return "Cannot convert .\(ext) to \(target)"
        case .unreadableFile(let name): return "Cannot read \(name)"
        case .conversionFailed(let reason): return reason
        case .cancelled: return "Cancelled"
        }
    }
}
