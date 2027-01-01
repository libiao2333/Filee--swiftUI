import XCTest
import CoreGraphics
import ImageIO
import AVFoundation
import UniformTypeIdentifiers
@testable import FileeKit

final class FileeKitTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("FileeTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    // MARK: - Helpers

    private func makePNG(name: String = "sample.png", width: Int = 200, height: Int = 120) throws -> URL {
        let space = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.setFillColor(CGColor(red: 0.5, green: 0.47, blue: 0.87, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: 40, y: 20, width: 80, height: 80))
        let image = ctx.makeImage()!
        let url = tempDir.appendingPathComponent(name)
        let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        return url
    }

    private func makeWAV(name: String = "tone.wav", seconds: Double = 0.5) throws -> URL {
        let sampleRate = 44100.0
        let frames = Int(sampleRate * seconds)
        let channels = 2
        var samples = [Int16](repeating: 0, count: frames * channels)
        for i in 0..<frames {
            let value = Int16(sin(2.0 * Double.pi * 440.0 * Double(i) / sampleRate) * 12000.0)
            samples[i * 2] = value
            samples[i * 2 + 1] = value
        }
        let dataSize = samples.count * MemoryLayout<Int16>.size
        var data = Data()
        func append(_ string: String) { data.append(string.data(using: .ascii)!) }
        func append32(_ value: UInt32) { var v = value.littleEndian; withUnsafeBytes(of: &v) { data.append(contentsOf: $0) } }
        func append16(_ value: UInt16) { var v = value.littleEndian; withUnsafeBytes(of: &v) { data.append(contentsOf: $0) } }
        append("RIFF"); append32(UInt32(36 + dataSize)); append("WAVE")
        append("fmt "); append32(16); append16(1); append16(UInt16(channels))
        append32(UInt32(sampleRate)); append32(UInt32(sampleRate) * UInt32(channels) * 2)
        append16(UInt16(channels * 2)); append16(16)
        append("data"); append32(UInt32(dataSize))
        samples.withUnsafeBytes { data.append(contentsOf: $0) }
        let url = tempDir.appendingPathComponent(name)
        try data.write(to: url)
        return url
    }

    private func makeMP4(name: String = "clip.mp4", seconds: Double = 1.0) async throws -> URL {
        let url = tempDir.appendingPathComponent(name)
        try? FileManager.default.removeItem(at: url)
        let width = 320, height = 240
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
        ])
        writer.add(input)

        // A silent-video clip is not enough to test "Extract audio": add a quiet tone track.
        let sampleRate = 44100.0
        let audioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 64_000,
        ])
        audioInput.expectsMediaDataInRealTime = false
        writer.add(audioInput)

        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        let fps = 12
        let total = Int(seconds * Double(fps))
        for frame in 0..<total {
            while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 2_000_000) }
            var pixelBuffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pixelBuffer)
            guard let buffer = pixelBuffer else { continue }
            CVPixelBufferLockBaseAddress(buffer, [])
            let ctx = CGContext(
                data: CVPixelBufferGetBaseAddress(buffer),
                width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
            )!
            let t = Double(frame) / Double(total)
            ctx.setFillColor(CGColor(red: t, green: 0.3, blue: 0.8, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            CVPixelBufferUnlockBaseAddress(buffer, [])
            adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(fps)))
        }
        input.markAsFinished()

        let frames = Int(sampleRate * seconds)
        var pcm = [Int16](repeating: 0, count: frames)
        for i in 0..<frames {
            pcm[i] = Int16(sin(2.0 * Double.pi * 440.0 * Double(i) / sampleRate) * 6000.0)
        }
        let byteCount = frames * MemoryLayout<Int16>.size
        var asbd = AudioStreamBasicDescription(
            mSampleRate: sampleRate,
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked,
            mBytesPerPacket: 2,
            mFramesPerPacket: 1,
            mBytesPerFrame: 2,
            mChannelsPerFrame: 1,
            mBitsPerChannel: 16,
            mReserved: 0
        )
        var formatDescription: CMAudioFormatDescription?
        CMAudioFormatDescriptionCreate(
            allocator: kCFAllocatorDefault,
            asbd: &asbd,
            layoutSize: 0,
            layout: nil,
            magicCookieSize: 0,
            magicCookie: nil,
            extensions: nil,
            formatDescriptionOut: &formatDescription
        )
        var blockBuffer: CMBlockBuffer?
        CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault,
            memoryBlock: nil,
            blockLength: byteCount,
            blockAllocator: kCFAllocatorDefault,
            customBlockSource: nil,
            offsetToData: 0,
            dataLength: byteCount,
            flags: 0,
            blockBufferOut: &blockBuffer
        )
        if let blockBuffer {
            pcm.withUnsafeBytes { raw in
                _ = CMBlockBufferReplaceDataBytes(with: raw.baseAddress!, blockBuffer: blockBuffer, offsetIntoDestination: 0, dataLength: byteCount)
            }
            var timing = CMSampleTimingInfo(
                duration: CMTime(value: 1, timescale: CMTimeScale(sampleRate)),
                presentationTimeStamp: .zero,
                decodeTimeStamp: .invalid
            )
            var sampleSize = 2
            var sampleBuffer: CMSampleBuffer?
            CMSampleBufferCreate(
                allocator: kCFAllocatorDefault,
                dataBuffer: blockBuffer,
                dataReady: true,
                makeDataReadyCallback: nil,
                refcon: nil,
                formatDescription: formatDescription,
                sampleCount: frames,
                sampleTimingEntryCount: 1,
                sampleTimingArray: &timing,
                sampleSizeEntryCount: 1,
                sampleSizeArray: &sampleSize,
                sampleBufferOut: &sampleBuffer
            )
            if let sampleBuffer {
                while !audioInput.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 2_000_000) }
                audioInput.append(sampleBuffer)
            }
        }
        audioInput.markAsFinished()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            writer.finishWriting { continuation.resume() }
        }
        XCTAssertEqual(writer.status, .completed, writer.error?.localizedDescription ?? "")
        return url
    }

    private func settingsSameFolder() -> AppSettings {
        var settings = AppSettings()
        settings.outputLocation = .sameFolder
        settings.conflictPolicy = .rename
        return settings
    }

    // MARK: - Registry & routing

    func testRegistryLookup() {
        XCTAssertEqual(FormatRegistry.detect(url: URL(fileURLWithPath: "/tmp/a.JPG"))?.id, "jpg")
        XCTAssertEqual(FormatRegistry.detect(url: URL(fileURLWithPath: "/tmp/a.jpeg"))?.id, "jpg")
        XCTAssertEqual(FormatRegistry.detect(url: URL(fileURLWithPath: "/tmp/a.heif"))?.id, "heic")
        XCTAssertNil(FormatRegistry.detect(url: URL(fileURLWithPath: "/tmp/a.unknown")))
    }

    func testProfileSelection() {
        let profiles = BuiltInData.createProfiles()
        let image = URL(fileURLWithPath: "/tmp/a.png")
        let pdf = URL(fileURLWithPath: "/tmp/a.pdf")
        let audio = URL(fileURLWithPath: "/tmp/a.mp3")
        XCTAssertEqual(ProfileSelector.select(profiles: profiles, files: [image])?.id, "images")
        XCTAssertEqual(ProfileSelector.select(profiles: profiles, files: [pdf])?.id, "pdf")
        XCTAssertEqual(ProfileSelector.select(profiles: profiles, files: [audio])?.id, "audio")
        XCTAssertEqual(ProfileSelector.select(profiles: profiles, files: [image, audio])?.id, "mixed")
    }

    func testRoutes() {
        let png = URL(fileURLWithPath: "/tmp/a.png")
        let mp4 = URL(fileURLWithPath: "/tmp/a.mp4")
        let mp3 = URL(fileURLWithPath: "/tmp/a.mp3")
        let pdf = URL(fileURLWithPath: "/tmp/a.pdf")
        let txt = URL(fileURLWithPath: "/tmp/a.txt")

        let presets = Dictionary(uniqueKeysWithValues: BuiltInData.createPresets().map { ($0.id, $0) })
        XCTAssertEqual(RoutePlanner.plan(source: png, preset: presets["to-jpg"]!)?.kind, .image(formatID: "jpg"))
        XCTAssertEqual(RoutePlanner.plan(source: png, preset: presets["to-pdf"]!)?.kind, .imagesToPDF)
        XCTAssertEqual(RoutePlanner.plan(source: mp4, preset: presets["to-gif"]!)?.kind, .videoToGIF)
        XCTAssertEqual(RoutePlanner.plan(source: mp4, preset: presets["extract-audio"]!)?.kind, .audio(formatID: "m4a", codec: "aac"))
        XCTAssertEqual(RoutePlanner.plan(source: mp3, preset: presets["to-wav"]!)?.kind, .audio(formatID: "wav", codec: nil))
        XCTAssertEqual(RoutePlanner.plan(source: pdf, preset: presets["to-png"]!)?.kind, .pdfPages(imageFormatID: "png"))
        XCTAssertEqual(RoutePlanner.plan(source: pdf, preset: presets["to-txt"]!)?.kind, .pdfToText)
        XCTAssertEqual(RoutePlanner.plan(source: txt, preset: presets["to-pdf"]!)?.kind, .textToPDF)
        XCTAssertNil(RoutePlanner.plan(source: mp3, preset: presets["to-png"]!))
        XCTAssertNil(RoutePlanner.plan(source: png, preset: presets["to-mp4"]!))
    }

    func testAvailability() {
        let presets = Dictionary(uniqueKeysWithValues: BuiltInData.createPresets().map { ($0.id, $0) })
        let png = URL(fileURLWithPath: "/tmp/a.png")
        let png2 = URL(fileURLWithPath: "/tmp/b.png")
        let pdf = URL(fileURLWithPath: "/tmp/a.pdf")
        let mp3 = URL(fileURLWithPath: "/tmp/a.mp3")

        XCTAssertTrue(AvailabilityChecker.isAvailable(preset: presets["to-jpg"]!, files: [png, png2]))
        XCTAssertFalse(AvailabilityChecker.isAvailable(preset: presets["merge-pdf"]!, files: [png]))
        XCTAssertTrue(AvailabilityChecker.isAvailable(preset: presets["merge-pdf"]!, files: [png, pdf]))
        XCTAssertTrue(AvailabilityChecker.isAvailable(preset: presets["to-pdf"]!, files: [png, pdf]))
        let mixed = AvailabilityChecker.availability(preset: presets["to-png"]!, files: [png, mp3])
        XCTAssertTrue(mixed.isAvailable)
        XCTAssertTrue(mixed.isPartial)
        XCTAssertEqual(mixed.routableCount, 1)
    }

    // MARK: - Images

    func testImageConversions() async throws {
        let png = try makePNG()
        let presets = Dictionary(uniqueKeysWithValues: BuiltInData.createPresets().map { ($0.id, $0) })
        let settings = settingsSameFolder()

        for presetID in ["to-jpg", "to-heic", "to-avif", "to-tiff", "to-bmp", "to-gif", "to-ico"] {
            let preset = presets[presetID]!
            let outcome = try await ConversionEngine.run(inputs: [png], preset: preset, settings: settings, progress: { _ in })
            XCTAssertEqual(outcome.outputs.count, 1, "\(presetID): \(outcome.failures)")
            let output = outcome.outputs[0]
            XCTAssertTrue(FileManager.default.fileExists(atPath: output.path))
            let size = (try? FileManager.default.attributesOfItem(atPath: output.path)[.size] as? NSNumber)?.int64Value ?? 0
            XCTAssertGreaterThan(size, 0, presetID)
            XCTAssertEqual(output.pathExtension, preset.outputExtension(sourceExtension: "png"))
        }

        // Resize 50%
        let half = try await ConversionEngine.run(inputs: [png], preset: presets["half-size"]!, settings: settings, progress: { _ in })
        let dims = ImageConverter.dimensions(of: half.outputs[0])
        XCTAssertEqual(dims?.width, 100)
        XCTAssertEqual(dims?.height, 60)
        XCTAssertTrue(half.outputs[0].lastPathComponent.contains("_50"))

        // Grayscale
        let gray = try await ConversionEngine.run(inputs: [png], preset: presets["grayscale"]!, settings: settings, progress: { _ in })
        XCTAssertEqual(gray.outputs.count, 1)
        XCTAssertEqual(gray.outputs[0].pathExtension, "png")
    }

    func testImageToPDFAndBack() async throws {
        let png1 = try makePNG(name: "one.png", width: 300, height: 200)
        let png2 = try makePNG(name: "two.png", width: 200, height: 300)
        let presets = Dictionary(uniqueKeysWithValues: BuiltInData.createPresets().map { ($0.id, $0) })
        let settings = settingsSameFolder()

        let pdfOutcome = try await ConversionEngine.run(inputs: [png1, png2], preset: presets["to-pdf"]!, settings: settings, progress: { _ in })
        XCTAssertEqual(pdfOutcome.outputs.count, 2)
        XCTAssertEqual(PDFConverter.pageCount(of: pdfOutcome.outputs[0]), 1)

        // Merge PDF
        let merged = try await ConversionEngine.run(inputs: [pdfOutcome.outputs[0], pdfOutcome.outputs[1]], preset: presets["merge-pdf"]!, settings: settings, progress: { _ in })
        XCTAssertEqual(merged.outputs.count, 1)
        XCTAssertEqual(PDFConverter.pageCount(of: merged.outputs[0]), 2)

        // PDF → PNG (multi page)
        let pages = try await ConversionEngine.run(inputs: [merged.outputs[0]], preset: presets["to-png"]!, settings: settings, progress: { _ in })
        XCTAssertEqual(pages.outputs.count, 2)
        XCTAssertTrue(pages.outputs[0].lastPathComponent.contains("-1"))
        XCTAssertTrue(pages.outputs[1].lastPathComponent.contains("-2"))

        // PDF → TXT
        let txt = try await ConversionEngine.run(inputs: [merged.outputs[0]], preset: presets["to-txt"]!, settings: settings, progress: { _ in })
        XCTAssertEqual(txt.outputs.count, 1)
    }

    // MARK: - Text

    func testTextConversions() async throws {
        let txtURL = tempDir.appendingPathComponent("note.txt")
        try "Hello Filee\nSecond line <tag> & stuff".write(to: txtURL, atomically: true, encoding: .utf8)
        let presets = Dictionary(uniqueKeysWithValues: BuiltInData.createPresets().map { ($0.id, $0) })
        let settings = settingsSameFolder()

        let pdf = try await ConversionEngine.run(inputs: [txtURL], preset: presets["to-pdf"]!, settings: settings, progress: { _ in })
        XCTAssertEqual(pdf.outputs.count, 1)
        let pdfText = try PDFConverter.pdfToText(input: pdf.outputs[0])
        XCTAssertTrue(pdfText.contains("Hello Filee"))

        let html = try await ConversionEngine.run(inputs: [txtURL], preset: presets["to-html"]!, settings: settings, progress: { _ in })
        let htmlString = try String(contentsOf: html.outputs[0], encoding: .utf8)
        XCTAssertTrue(htmlString.contains("&lt;tag&gt;"))

        let rtf = try await ConversionEngine.run(inputs: [txtURL], preset: presets["to-rtf"]!, settings: settings, progress: { _ in })
        XCTAssertGreaterThan(rtf.outputs.count, 0)

        // HTML → TXT strips tags
        let back = try await ConversionEngine.run(inputs: [html.outputs[0]], preset: presets["to-txt"]!, settings: settings, progress: { _ in })
        let plain = try String(contentsOf: back.outputs[0], encoding: .utf8)
        XCTAssertTrue(plain.contains("Hello Filee"))
        XCTAssertFalse(plain.contains("<p>"))
    }

    // MARK: - Audio

    func testAudioConversions() async throws {
        let wav = try makeWAV()
        let presets = Dictionary(uniqueKeysWithValues: BuiltInData.createPresets().map { ($0.id, $0) })
        let settings = settingsSameFolder()

        for presetID in ["to-m4a", "to-wav", "to-aiff", "to-alac"] {
            let outcome = try await ConversionEngine.run(inputs: [wav], preset: presets[presetID]!, settings: settings, progress: { _ in })
            XCTAssertEqual(outcome.outputs.count, 1, "\(presetID): \(outcome.failures)")
            let size = (try? FileManager.default.attributesOfItem(atPath: outcome.outputs[0].path)[.size] as? NSNumber)?.int64Value ?? 0
            XCTAssertGreaterThan(size, 100, presetID)
        }
    }

    // MARK: - Video

    func testVideoConversions() async throws {
        let mp4 = try await makeMP4()
        let presets = Dictionary(uniqueKeysWithValues: BuiltInData.createPresets().map { ($0.id, $0) })
        let settings = settingsSameFolder()

        let mov = try await ConversionEngine.run(inputs: [mp4], preset: presets["to-mov"]!, settings: settings, progress: { _ in })
        XCTAssertEqual(mov.outputs.count, 1, "\(mov.failures)")
        XCTAssertEqual(mov.outputs[0].pathExtension, "mov")

        let audio = try await ConversionEngine.run(inputs: [mp4], preset: presets["extract-audio"]!, settings: settings, progress: { _ in })
        XCTAssertEqual(audio.outputs.count, 1, "\(audio.failures)")
        XCTAssertEqual(audio.outputs[0].pathExtension, "m4a")

        let gif = try await ConversionEngine.run(inputs: [mp4], preset: presets["to-gif"]!, settings: settings, progress: { _ in })
        XCTAssertEqual(gif.outputs.count, 1, "\(gif.failures)")
        XCTAssertEqual(gif.outputs[0].pathExtension, "gif")
    }

    // MARK: - Output naming

    func testConflictRenaming() throws {
        var settings = AppSettings()
        settings.conflictPolicy = .rename
        var reserved = Set<String>()
        let dir = tempDir!
        let source = dir.appendingPathComponent("trip.png")
        try Data().write(to: source)
        try Data().write(to: dir.appendingPathComponent("trip.jpg"))

        let first = OutputPathResolver.resolve(directory: dir, baseName: "trip", fileExtension: "jpg", source: source, settings: settings, reserved: &reserved)
        XCTAssertEqual(first?.lastPathComponent, "trip (2).jpg")

        // Never overwrite the source itself.
        let same = OutputPathResolver.resolve(directory: dir, baseName: "trip", fileExtension: "png", source: source, settings: settings, reserved: &reserved)
        XCTAssertEqual(same?.lastPathComponent, "trip (2).png")

        settings.conflictPolicy = .skip
        let skipped = OutputPathResolver.resolve(directory: dir, baseName: "trip", fileExtension: "jpg", source: source, settings: settings, reserved: &reserved)
        XCTAssertNil(skipped)
    }
}
