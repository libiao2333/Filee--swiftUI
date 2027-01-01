import Foundation
import Observation
import SwiftUI
import FileeKit

#if os(macOS)
import AppKit
#endif

struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let isError: Bool
}

struct DonutSlice: Identifiable, Equatable {
    let preset: Preset
    let availability: PresetAvailability
    var id: String { preset.id }
    var isAvailable: Bool { availability.isAvailable }
    var isPartial: Bool { availability.isPartial }
}

enum SidebarPage: String, CaseIterable, Identifiable {
    case home
    case general
    case toolbar
    case presets
    case theme
    case about

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .home: return "nav.home"
        case .general: return "nav.general"
        case .toolbar: return "nav.toolbar"
        case .presets: return "nav.presets"
        case .theme: return "nav.theme"
        case .about: return "nav.about"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .general: return "gearshape.fill"
        case .toolbar: return "circle.hexagongrid.fill"
        case .presets: return "slider.horizontal.3"
        case .theme: return "paintpalette.fill"
        case .about: return "info.circle.fill"
        }
    }
}

/// Root application state shared by every window, tab and the radial panel.
@MainActor
@Observable
final class AppModel {
    var settings: AppSettings
    var presets: [Preset]
    var profiles: [ToolbarProfile]
    let history: HistoryStore
    let queue: JobQueue
    var toast: ToastMessage?

    #if os(macOS)
    @ObservationIgnored let radial = RadialPanelController()
    @ObservationIgnored let accessibility = AccessibilityPermission()
    #endif

    private var toastTask: Task<Void, Never>?

    init() {
        settings = AppModel.loadSettings()
        presets = AppModel.loadPresets()
        profiles = AppModel.loadProfiles()
        history = HistoryStore()
        queue = JobQueue(history: history)

        queue.onJobFinished = { [weak self] job in
            self?.handleJobFinished(job)
        }

        #if os(macOS)
        radial.attach(model: self)
        #endif
    }

    // MARK: - Persistence

    private static var settingsURL: URL { FileePaths.appSupportDirectory.appendingPathComponent("settings.json") }
    private static var presetsURL: URL { FileePaths.appSupportDirectory.appendingPathComponent("presets.json") }
    private static var profilesURL: URL { FileePaths.appSupportDirectory.appendingPathComponent("profiles.json") }

    private static func loadSettings() -> AppSettings {
        guard let data = try? Data(contentsOf: settingsURL),
              let value = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return value
    }

    private static func loadPresets() -> [Preset] {
        guard let data = try? Data(contentsOf: presetsURL),
              let value = try? JSONDecoder().decode([Preset].self, from: data),
              !value.isEmpty else {
            return BuiltInData.createPresets()
        }
        return value
    }

    private static func loadProfiles() -> [ToolbarProfile] {
        guard let data = try? Data(contentsOf: profilesURL),
              let value = try? JSONDecoder().decode([ToolbarProfile].self, from: data),
              !value.isEmpty else {
            return BuiltInData.createProfiles()
        }
        return value
    }

    func persistSettings() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(settings) {
            try? data.write(to: AppModel.settingsURL, options: .atomic)
        }
    }

    func persistPresets() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(presets) {
            try? data.write(to: AppModel.presetsURL, options: .atomic)
        }
    }

    func persistProfiles() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(profiles) {
            try? data.write(to: AppModel.profilesURL, options: .atomic)
        }
    }

    // MARK: - Names

    func displayName(for preset: Preset) -> String {
        if let key = preset.nameKey {
            return String(localized: String.LocalizationValue(key))
        }
        return preset.name
    }

    func displayName(for profile: ToolbarProfile) -> String {
        if let key = profile.nameKey {
            return String(localized: String.LocalizationValue(key))
        }
        return profile.name
    }

    func caption(for preset: Preset) -> String? {
        if preset.captionSameFormat {
            return String(localized: "donut.same_format")
        }
        return preset.caption
    }

    // MARK: - Presets & profiles

    func preset(id: String) -> Preset? {
        presets.first { $0.id == id }
    }

    func profile(for files: [URL]) -> ToolbarProfile {
        if let match = ProfileSelector.select(profiles: profiles, files: files) {
            return match
        }
        return profiles.first ?? BuiltInData.createProfiles()[0]
    }

    /// Slices of one face of a profile, with per-file availability for the dropped files.
    func slices(for profile: ToolbarProfile, face: DonutFace, files: [URL]) -> [DonutSlice] {
        profile.presetIDs(for: face).compactMap { id in
            guard let preset = preset(id: id) else { return nil }
            let availability: PresetAvailability
            if files.isEmpty {
                availability = PresetAvailability(routableCount: 1, totalCount: 1)
            } else {
                availability = AvailabilityChecker.availability(preset: preset, files: files)
            }
            return DonutSlice(preset: preset, availability: availability)
        }
    }

    /// Presets that can be added to a profile's donut (not already on either face and compatible).
    func addablePresets(for profile: ToolbarProfile) -> [Preset] {
        let used = Set(profile.front + profile.back)
        return presets.filter { !used.contains($0.id) && isCompatible($0, with: profile) }
    }

    /// Every preset that can run for these files: the donut's presets first, then the rest of the library.
    func availablePresets(for files: [URL]) -> [Preset] {
        guard !files.isEmpty else { return [] }
        let profile = profile(for: files)
        let ordered = (profile.front + profile.back).compactMap { preset(id: $0) }
        var result = ordered.filter { AvailabilityChecker.isAvailable(preset: $0, files: files) }
        let used = Set(result.map { $0.id })
        for preset in presets where !used.contains(preset.id) {
            if AvailabilityChecker.isAvailable(preset: preset, files: files) {
                result.append(preset)
            }
        }
        return result
    }

    func isCompatible(_ preset: Preset, with profile: ToolbarProfile) -> Bool {
        if profile.isFallback { return true }
        if preset.isSameAsSource {
            return profile.category == .image
        }
        guard let target = FormatRegistry.format(id: preset.targetFormat) else { return false }
        switch profile.category {
        case .image:
            return target.category == .image || target.category == .pdf
        case .pdf:
            return target.category == .image || target.category == .pdf || target.id == "txt"
        case .audio:
            return target.category == .audio
        case .video:
            return target.category == .video || target.category == .audio || target.id == "gif"
        case .text:
            return target.category == .text || target.category == .pdf
        }
    }

    func updatePreset(_ preset: Preset) {
        guard let index = presets.firstIndex(where: { $0.id == preset.id }) else { return }
        presets[index] = preset
        persistPresets()
    }

    func addCustomPreset(_ preset: Preset) {
        presets.append(preset)
        persistPresets()
    }

    func deletePreset(id: String) {
        guard let preset = preset(id: id), !preset.isBuiltIn else { return }
        presets.removeAll { $0.id == id }
        for index in profiles.indices {
            profiles[index].front.removeAll { $0 == id }
            profiles[index].back.removeAll { $0 == id }
        }
        persistPresets()
        persistProfiles()
    }

    func resetPresets() {
        let custom = presets.filter { !$0.isBuiltIn }
        presets = BuiltInData.createPresets() + custom
        persistPresets()
    }

    func resetProfiles() {
        profiles = BuiltInData.createProfiles()
        persistProfiles()
    }

    func addPreset(id: String, to profileID: String, face: DonutFace) {
        guard let index = profiles.firstIndex(where: { $0.id == profileID }) else { return }
        guard !profiles[index].front.contains(id), !profiles[index].back.contains(id) else { return }
        switch face {
        case .front:
            guard profiles[index].front.count < FormatRegistry.maxSlicesPerFace else { return }
            profiles[index].front.append(id)
        case .back:
            guard profiles[index].back.count < FormatRegistry.maxSlicesPerFace else { return }
            profiles[index].back.append(id)
        }
        persistProfiles()
    }

    func removePreset(id: String, from profileID: String, face: DonutFace) {
        guard let index = profiles.firstIndex(where: { $0.id == profileID }) else { return }
        switch face {
        case .front: profiles[index].front.removeAll { $0 == id }
        case .back: profiles[index].back.removeAll { $0 == id }
        }
        persistProfiles()
    }

    func movePreset(id: String, in profileID: String, face: DonutFace, offset: Int) {
        guard let index = profiles.firstIndex(where: { $0.id == profileID }) else { return }
        var list = profiles[index].presetIDs(for: face)
        guard let current = list.firstIndex(of: id) else { return }
        let target = current + offset
        guard list.indices.contains(target) else { return }
        list.swapAt(current, target)
        switch face {
        case .front: profiles[index].front = list
        case .back: profiles[index].back = list
        }
        persistProfiles()
    }

    // MARK: - Conversion

    @discardableResult
    func convert(inputs: [URL], preset: Preset) -> UUID {
        queue.enqueue(
            inputs: inputs,
            preset: preset,
            settings: settings,
            presetName: displayName(for: preset)
        )
    }

    private func handleJobFinished(_ job: ConversionJob) {
        switch job.state {
        case .succeeded:
            let count = job.outputs.count
            if count > 0 {
                showToast(String(format: String(localized: "toast.done"), count, job.presetName))
            } else {
                showToast(String(localized: "toast.nothing_converted"), isError: true)
            }
            #if os(macOS)
            if settings.openAfterConvert, let first = job.outputs.first {
                NSWorkspace.shared.open(first)
            }
            #endif
        case .failed:
            showToast(job.errorMessage ?? String(localized: "toast.failed"), isError: true)
        default:
            break
        }
    }

    // MARK: - Toast

    func showToast(_ text: String, isError: Bool = false) {
        toast = ToastMessage(text: text, isError: isError)
        toastTask?.cancel()
        let id = toast?.id
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            guard !Task.isCancelled else { return }
            if self?.toast?.id == id {
                self?.toast = nil
            }
        }
    }
}
