import Foundation
import Observation

public enum JobState: String, Sendable {
    case queued
    case running
    case succeeded
    case failed
    case cancelled
}

public struct ConversionJob: Identifiable, Sendable {
    public let id: UUID
    public let inputs: [URL]
    public let preset: Preset
    public let presetName: String
    public let settings: AppSettings
    public var state: JobState = .queued
    public var progress: Double = 0
    public var outputs: [URL] = []
    public var skipped: [URL] = []
    public var failures: [String] = []
    public var errorMessage: String?
    public var createdAt: Date = Date()
    public var finishedAt: Date?

    public var isActive: Bool { state == .queued || state == .running }
    public var isFinished: Bool { !isActive }
    public var succeeded: Bool { state == .succeeded }
}

/// Sequential conversion queue; publishes progress for the UI and writes history entries.
@MainActor
@Observable
public final class JobQueue {
    public private(set) var jobs: [ConversionJob] = []

    /// Called on the main actor whenever a job finishes (succeeded, failed or cancelled).
    @ObservationIgnored public var onJobFinished: ((ConversionJob) -> Void)?

    private let history: HistoryStore
    private var worker: Task<Void, Never>?
    private var isProcessing = false

    public init(history: HistoryStore) {
        self.history = history
    }

    public func job(id: UUID) -> ConversionJob? {
        jobs.first { $0.id == id }
    }

    public var latestJob: ConversionJob? { jobs.first }

    @discardableResult
    public func enqueue(inputs: [URL], preset: Preset, settings: AppSettings, presetName: String) -> UUID {
        let job = ConversionJob(
            id: UUID(),
            inputs: inputs,
            preset: preset,
            presetName: presetName,
            settings: settings
        )
        jobs.insert(job, at: 0)
        if jobs.count > 60 { jobs.removeLast(jobs.count - 60) }
        startNextIfNeeded()
        return job.id
    }

    public func cancel(id: UUID) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        switch jobs[index].state {
        case .queued:
            jobs[index].state = .cancelled
            jobs[index].finishedAt = Date()
        case .running:
            worker?.cancel()
        default:
            break
        }
    }

    public func clearFinished() {
        jobs.removeAll { $0.isFinished }
    }

    /// Waits (polling) until the job finishes, for the radial panel's progress ring.
    public func waitUntilFinished(id: UUID) async -> ConversionJob? {
        while !Task.isCancelled {
            if let job = job(id: id), job.isFinished { return job }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        return job(id: id)
    }

    private func startNextIfNeeded() {
        guard !isProcessing else { return }
        guard let index = jobs.firstIndex(where: { $0.state == .queued }) else { return }
        isProcessing = true
        let jobID = jobs[index].id
        jobs[index].state = .running
        let job = jobs[index]

        worker = Task { [weak self] in
            do {
                let outcome = try await ConversionEngine.run(
                    inputs: job.inputs,
                    preset: job.preset,
                    settings: job.settings
                ) { progress in
                    Task { @MainActor [weak self] in
                        self?.updateProgress(jobID, progress)
                    }
                }
                self?.finish(jobID, outcome: outcome)
            } catch {
                self?.fail(jobID, error: error)
            }
            self?.isProcessing = false
            self?.startNextIfNeeded()
        }
    }

    private func updateProgress(_ id: UUID, _ value: Double) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        let clamped = min(max(value, 0), 1)
        if abs(clamped - jobs[index].progress) >= 0.004 || clamped >= 1 {
            jobs[index].progress = clamped
        }
    }

    private func finish(_ id: UUID, outcome: ConversionOutcome) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        jobs[index].state = .succeeded
        jobs[index].progress = 1
        jobs[index].outputs = outcome.outputs
        jobs[index].skipped = outcome.skipped
        jobs[index].failures = outcome.failures
        jobs[index].finishedAt = Date()
        recordHistory(for: jobs[index])
        onJobFinished?(jobs[index])
    }

    private func fail(_ id: UUID, error: Error) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        let cancelled = (error is CancellationError) || (error as? ConversionError == .cancelled)
        jobs[index].state = cancelled ? .cancelled : .failed
        jobs[index].errorMessage = cancelled ? nil : error.localizedDescription
        jobs[index].finishedAt = Date()
        if !cancelled {
            recordHistory(for: jobs[index])
        }
        onJobFinished?(jobs[index])
    }

    private func recordHistory(for job: ConversionJob) {
        let docsPath = FileePaths.documentsDirectory.standardizedFileURL.path
        let relative = job.outputs.compactMap { url -> String? in
            let path = url.standardizedFileURL.path
            guard path.hasPrefix(docsPath + "/") else { return nil }
            return String(path.dropFirst(docsPath.count + 1))
        }
        let entry = HistoryEntry(
            presetID: job.preset.id,
            presetName: job.presetName,
            targetExt: job.outputs.first?.pathExtension ?? job.preset.targetFormat,
            sourceNames: job.inputs.map { $0.lastPathComponent },
            outputs: job.outputs.map { $0.path },
            relativeOutputs: relative.count == job.outputs.count ? relative : nil,
            skippedCount: job.skipped.count,
            success: job.state == .succeeded,
            message: job.errorMessage ?? (job.failures.isEmpty ? nil : job.failures.joined(separator: "\n"))
        )
        history.add(entry)
    }
}
