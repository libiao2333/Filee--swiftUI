import Foundation
import AVFoundation

/// Audio transcoding with AVAssetReader / AVAssetWriter. Works for audio files and the
/// sound track of videos (extract audio).
public enum AudioConverter {
    public static func convert(
        input: URL,
        formatID: String,
        codec: String?,
        to output: URL,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let asset = AVURLAsset(url: input)
        let duration = try await asset.load(.duration)
        let tracks = try await asset.loadTracks(withMediaType: .audio)
        guard let audioTrack = tracks.first else {
            throw ConversionError.conversionFailed("No audio track in \(input.lastPathComponent)")
        }

        // Match the source's sample rate and channel count so no resampling is needed.
        var sampleRate: Double = 44100
        var channels: Int = 2
        if let descriptions = try? await audioTrack.load(.formatDescriptions),
           let first = descriptions.first {
            let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(first)?.pointee
            if let asbd {
                if asbd.mSampleRate > 0 { sampleRate = asbd.mSampleRate }
                if asbd.mChannelsPerFrame > 0 { channels = min(2, Int(asbd.mChannelsPerFrame)) }
            }
        }

        let reader = try AVAssetReader(asset: asset)
        let pcmSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: channels,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        let readerOutput = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: pcmSettings)
        readerOutput.alwaysCopiesSampleData = false
        guard reader.canAdd(readerOutput) else {
            throw ConversionError.conversionFailed("Cannot decode audio in \(input.lastPathComponent)")
        }
        reader.add(readerOutput)

        let fileType: AVFileType
        var writerSettings: [String: Any]
        switch formatID {
        case "m4a":
            fileType = .m4a
            if codec == "alac" {
                writerSettings = [
                    AVFormatIDKey: kAudioFormatAppleLossless,
                    AVSampleRateKey: sampleRate,
                    AVNumberOfChannelsKey: channels,
                    AVEncoderBitDepthHintKey: 16,
                ]
            } else {
                writerSettings = [
                    AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: sampleRate,
                    AVNumberOfChannelsKey: channels,
                    AVEncoderBitRateKey: 192_000,
                ]
            }
        case "wav":
            fileType = .wav
            writerSettings = [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: sampleRate,
                AVNumberOfChannelsKey: channels,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ]
        case "aiff":
            fileType = .aiff
            writerSettings = [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: sampleRate,
                AVNumberOfChannelsKey: channels,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: true,
                AVLinearPCMIsNonInterleaved: false,
            ]
        default:
            throw ConversionError.unsupportedFormat(formatID)
        }

        try? FileManager.default.removeItem(at: output)
        let writer = try AVAssetWriter(outputURL: output, fileType: fileType)
        let writerInput = AVAssetWriterInput(mediaType: .audio, outputSettings: writerSettings)
        writerInput.expectsMediaDataInRealTime = false
        guard writer.canAdd(writerInput) else {
            throw ConversionError.conversionFailed("Cannot encode \(formatID)")
        }
        writer.add(writerInput)
        guard writer.startWriting() else {
            throw writer.error ?? ConversionError.conversionFailed("Cannot start writing")
        }
        writer.startSession(atSourceTime: .zero)
        guard reader.startReading() else {
            throw reader.error ?? ConversionError.conversionFailed("Cannot read audio")
        }

        let totalSeconds = max(duration.seconds, 0.001)
        while let sample = readerOutput.copyNextSampleBuffer() {
            try Task.checkCancellation()
            while !writerInput.isReadyForMoreMediaData {
                if writer.status == .failed || reader.status == .failed { break }
                try await Task.sleep(nanoseconds: 4_000_000)
            }
            if writer.status == .failed {
                throw writer.error ?? ConversionError.conversionFailed("Audio encoding failed")
            }
            guard writerInput.append(sample) else {
                throw writer.error ?? ConversionError.conversionFailed("Audio encoding failed")
            }
            let pts = CMSampleBufferGetPresentationTimeStamp(sample)
            progress(min(1, max(0, pts.seconds / totalSeconds)))
        }

        writerInput.markAsFinished()
        if reader.status == .failed {
            writer.cancelWriting()
            throw reader.error ?? ConversionError.conversionFailed("Cannot read audio")
        }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            writer.finishWriting { continuation.resume() }
        }
        if writer.status != .completed {
            throw writer.error ?? ConversionError.conversionFailed("Audio encoding failed")
        }
        progress(1)
    }
}
