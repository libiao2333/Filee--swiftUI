import Foundation

public struct ConversionOutcome: Sendable {
    public var outputs: [URL]
    public var skipped: [URL]
    public var failures: [String]

    public init(outputs: [URL] = [], skipped: [URL] = [], failures: [String] = []) {
        self.outputs = outputs
        self.skipped = skipped
        self.failures = failures
    }
}

/// Runs a preset over a set of input files, producing outputs in the resolved destination.
public enum ConversionEngine {
    public static func run(
        inputs: [URL],
        preset: Preset,
        settings: AppSettings,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> ConversionOutcome {
        var reserved = Set<String>()
        var outcome = ConversionOutcome()
        let total = max(inputs.count, 1)

        do {
            if preset.action == .mergePDF {
                let outputs = try await runMergePDF(
                    inputs: inputs,
                    preset: preset,
                    settings: settings,
                    reserved: &reserved,
                    progress: progress
                )
                outcome.outputs = outputs
                outcome.skipped = inputs.filter { !RoutePlanner.canMakePDF(url: $0) }
                if outputs.isEmpty {
                    throw ConversionError.conversionFailed("Merge PDF needs at least two documents")
                }
                return outcome
            }

            for (index, input) in inputs.enumerated() {
                try Task.checkCancellation()

                guard let route = RoutePlanner.plan(source: input, preset: preset) else {
                    outcome.skipped.append(input)
                    progress(Double(index + 1) / Double(total))
                    continue
                }

                let fileBase = Double(index) / Double(total)
                let fileSpan = 1.0 / Double(total)
                let fileProgress: @Sendable (Double) -> Void = { value in
                    progress(fileBase + min(max(value, 0), 1) * fileSpan)
                }

                do {
                    let produced = try await runSingle(
                        input: input,
                        route: route,
                        preset: preset,
                        settings: settings,
                        reserved: &reserved,
                        progress: fileProgress
                    )
                    outcome.outputs.append(contentsOf: produced)
                } catch is CancellationError {
                    throw ConversionError.cancelled
                } catch {
                    outcome.failures.append("\(input.lastPathComponent): \(error.localizedDescription)")
                }
                progress(Double(index + 1) / Double(total))
            }

            if outcome.outputs.isEmpty {
                if let first = outcome.failures.first {
                    throw ConversionError.conversionFailed(first)
                }
                if !outcome.skipped.isEmpty {
                    throw ConversionError.conversionFailed("No file could be converted with this preset")
                }
            }
            return outcome
        } catch {
            // Clean up partial outputs created by this run.
            for url in outcome.outputs {
                try? FileManager.default.removeItem(at: url)
            }
            throw error
        }
    }

    // MARK: - Single file

    private static func runSingle(
        input: URL,
        route: PlannedRoute,
        preset: Preset,
        settings: AppSettings,
        reserved: inout Set<String>,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> [URL] {
        let directory = OutputPathResolver.outputDirectory(for: input, settings: settings)
        let baseName = OutputPathResolver.baseName(for: input, pattern: preset.outputPattern)
        let ext = route.outputExtension

        func resolve() -> URL? {
            OutputPathResolver.resolve(
                directory: directory,
                baseName: baseName,
                fileExtension: ext,
                source: input,
                settings: settings,
                reserved: &reserved
            )
        }

        switch route.kind {
        case .copy:
            guard let output = resolve() else { return [] }
            try FileManager.default.copyItem(at: input, to: output)
            progress(1)
            return [output]

        case .image(let formatID):
            guard let output = resolve() else { return [] }
            try ImageConverter.convert(
                input: input,
                targetFormatID: formatID,
                quality: preset.quality,
                resizePercent: preset.resizePercent,
                grayscale: preset.grayscale,
                to: output
            )
            return try finalize([output], input: input, onlyIfSmaller: preset.onlyIfSmaller)

        case .imagesToPDF:
            guard let output = resolve() else { return [] }
            try PDFConverter.imagesToPDF(inputs: [input], to: output)
            progress(1)
            return [output]

        case .pdfPages(let imageFormatID):
            let outputs = try PDFConverter.pdfToImages(
                input: input,
                formatID: imageFormatID,
                quality: preset.quality,
                outputDirectory: directory,
                baseName: baseName,
                sourceURL: input,
                settings: settings,
                reserved: &reserved,
                progress: progress
            )
            return try finalize(outputs, input: input, onlyIfSmaller: preset.onlyIfSmaller)

        case .pdfToText:
            guard let output = resolve() else { return [] }
            let text = try PDFConverter.pdfToText(input: input)
            try text.write(to: output, atomically: true, encoding: .utf8)
            progress(1)
            return [output]

        case .textToPDF:
            guard let output = resolve() else { return [] }
            let text = try TextConverter.plainText(from: input)
            try PDFConverter.textToPDF(text: text, to: output)
            progress(1)
            return [output]

        case .textConvert(let formatID):
            guard let output = resolve() else { return [] }
            try TextConverter.convert(input: input, formatID: formatID, to: output)
            progress(1)
            return [output]

        case .audio(let formatID, let codec):
            guard let output = resolve() else { return [] }
            try await AudioConverter.convert(
                input: input,
                formatID: formatID,
                codec: codec,
                to: output,
                progress: progress
            )
            return [output]

        case .video(let fileType, let videoPreset):
            guard let output = resolve() else { return [] }
            try await VideoConverter.convert(
                input: input,
                fileType: fileType,
                preset: videoPreset,
                to: output,
                progress: progress
            )
            return [output]

        case .videoToGIF:
            guard let output = resolve() else { return [] }
            try await VideoConverter.toGIF(input: input, to: output, progress: progress)
            return try finalize([output], input: input, onlyIfSmaller: preset.onlyIfSmaller)

        case .mergePDF:
            // Handled at job level.
            return []
        }
    }

    /// Enforces "only if smaller": removes outputs that didn't shrink the file.
    private static func finalize(_ outputs: [URL], input: URL, onlyIfSmaller: Bool) throws -> [URL] {
        guard onlyIfSmaller, !outputs.isEmpty else { return outputs }
        let sourceSize = (try? FileManager.default.attributesOfItem(atPath: input.path)[.size] as? NSNumber)?.int64Value ?? Int64.max
        let outputSize = outputs.reduce(Int64(0)) { sum, url in
            sum + ((try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.int64Value ?? 0)
        }
        if outputSize >= sourceSize {
            for url in outputs { try? FileManager.default.removeItem(at: url) }
            return []
        }
        return outputs
    }

    // MARK: - Merge PDF

    private static func runMergePDF(
        inputs: [URL],
        preset: Preset,
        settings: AppSettings,
        reserved: inout Set<String>,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> [URL] {
        let mergeable = inputs.filter { RoutePlanner.canMakePDF(url: $0) }
        guard mergeable.count >= 2 else { return [] }

        let tempDir = FileePaths.workDirectory.appendingPathComponent("merge-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        var pdfInputs: [URL] = []
        for (index, input) in mergeable.enumerated() {
            try Task.checkCancellation()
            guard let format = FormatRegistry.detect(url: input) else { continue }
            switch format.category {
            case .pdf:
                pdfInputs.append(input)
            case .image:
                let temp = tempDir.appendingPathComponent("\(index).pdf")
                try PDFConverter.imagesToPDF(inputs: [input], to: temp)
                pdfInputs.append(temp)
            case .text:
                let temp = tempDir.appendingPathComponent("\(index).pdf")
                let text = try TextConverter.plainText(from: input)
                try PDFConverter.textToPDF(text: text, to: temp)
                pdfInputs.append(temp)
            default:
                break
            }
            progress(Double(index + 1) / Double(mergeable.count) * 0.6)
        }

        guard pdfInputs.count >= 2 else { return [] }
        let first = mergeable[0]
        let directory = OutputPathResolver.outputDirectory(for: first, settings: settings)
        let baseName = OutputPathResolver.baseName(for: first, pattern: preset.outputPattern)
        guard let output = OutputPathResolver.resolve(
            directory: directory,
            baseName: baseName,
            fileExtension: "pdf",
            source: first,
            settings: settings,
            reserved: &reserved
        ) else {
            return []
        }
        try PDFConverter.mergePDFs(inputs: pdfInputs, to: output)
        progress(1)
        return [output]
    }
}
