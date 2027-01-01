#if os(macOS)
import AppKit
import ApplicationServices
import Observation
import FileeKit

/// Global mouse/keyboard events used to detect the "hold ⌥ and drag" gesture.
final class GlobalInputMonitor {
    enum Event {
        case mouseDown(CGPoint, NSEvent.ModifierFlags)
        case mouseDragged(CGPoint, NSEvent.ModifierFlags)
        case mouseUp(CGPoint, NSEvent.ModifierFlags)
        case flagsChanged(NSEvent.ModifierFlags)
        case scrollWheel(deltaY: CGFloat)
        case keyDown(UInt16)
    }

    var onEvent: ((Event) -> Void)?
    private var monitors: [Any] = []

    func start() {
        stop()
        let mask: NSEvent.EventTypeMask = [
            .leftMouseDown, .leftMouseDragged, .leftMouseUp,
            .flagsChanged, .scrollWheel, .keyDown,
        ]
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] event in
            self?.dispatch(event)
        }) {
            monitors.append(monitor)
        }
    }

    func stop() {
        for monitor in monitors {
            NSEvent.removeMonitor(monitor)
        }
        monitors.removeAll()
    }

    private func dispatch(_ event: NSEvent) {
        let location = NSEvent.mouseLocation
        switch event.type {
        case .leftMouseDown:
            onEvent?(.mouseDown(location, event.modifierFlags))
        case .leftMouseDragged:
            onEvent?(.mouseDragged(location, event.modifierFlags))
        case .leftMouseUp:
            onEvent?(.mouseUp(location, event.modifierFlags))
        case .flagsChanged:
            onEvent?(.flagsChanged(event.modifierFlags))
        case .scrollWheel:
            onEvent?(.scrollWheel(deltaY: event.scrollingDeltaY))
        case .keyDown:
            onEvent?(.keyDown(event.keyCode))
        default:
            break
        }
    }
}

/// Tracks whether Filee may monitor input for the drag gesture (macOS Accessibility permission).
@MainActor
@Observable
final class AccessibilityPermission {
    var isTrusted: Bool = AXIsProcessTrusted()
    private var timer: Timer?

    init() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
    }

    func refresh() {
        let trusted = AXIsProcessTrusted()
        if trusted != isTrusted {
            isTrusted = trusted
        }
    }

    func request() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        refresh()
    }

    func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

extension TriggerModifier {
    func isHeld(in flags: NSEvent.ModifierFlags) -> Bool {
        switch self {
        case .option: return flags.contains(.option)
        case .control: return flags.contains(.control)
        case .command: return flags.contains(.command)
        }
    }
}
#endif
