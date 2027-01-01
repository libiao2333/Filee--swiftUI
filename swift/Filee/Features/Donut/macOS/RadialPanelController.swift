#if os(macOS)
import AppKit
import SwiftUI
import FileeKit

/// Transparent, non-activating panel that floats at the cursor.
final class RadialPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Content view that receives file drags from Finder and maps them to panel coordinates.
final class PanelContentView: NSView {
    var onDragEntered: (([URL], CGPoint) -> Void)?
    var onDragUpdated: ((CGPoint) -> Void)?
    var onDragExited: (() -> Void)?
    var onDrop: (([URL], CGPoint) -> Bool)?

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL])
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func fileURLs(from info: NSDraggingInfo) -> [URL] {
        let pasteboard = info.draggingPasteboard
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] {
            return urls
        }
        return []
    }

    private func localPoint(_ info: NSDraggingInfo) -> CGPoint {
        convert(info.draggingLocation, from: nil)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let urls = fileURLs(from: sender)
        onDragEntered?(urls, localPoint(sender))
        return urls.isEmpty ? [] : .copy
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        onDragUpdated?(localPoint(sender))
        return .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        onDragExited?()
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        true
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = fileURLs(from: sender)
        return onDrop?(urls, localPoint(sender)) ?? false
    }
}

/// Owns the cursor donut panel, the global drag gesture and the conversion progress ring.
@MainActor
final class RadialPanelController {
    private weak var model: AppModel?
    private var panel: RadialPanel?
    private var contentView: PanelContentView?
    private let monitor = GlobalInputMonitor()
    let session = DonutSession()

    // Gesture state
    private var isPressed = false
    private var pressPoint: CGPoint = .zero
    private var draggedFarEnough = false
    private var shownByGesture = false
    private let dragThreshold: CGFloat = 8

    private var hideTask: Task<Void, Never>?
    private var jobWatchTask: Task<Void, Never>?

    func attach(model: AppModel) {
        self.model = model
        monitor.onEvent = { [weak self] event in
            self?.handle(event)
        }
        monitor.start()
    }

    // MARK: - Panel lifecycle

    private func ensurePanel() {
        guard panel == nil, let model else { return }
        let panel = RadialPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.ignoresMouseEvents = false
        panel.acceptsMouseMovedEvents = true
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]

        let container = PanelContentView(frame: .zero)
        container.autoresizingMask = [.width, .height]

        let host = NSHostingView(rootView: DonutPanelView(
            model: model,
            session: session,
            onFlip: { [weak self] in self?.flip() }
        ))
        host.frame = container.bounds
        host.autoresizingMask = [.width, .height]
        container.addSubview(host)
        panel.contentView = container

        container.onDragEntered = { [weak self] urls, point in
            self?.handleDragEntered(urls, at: point)
        }
        container.onDragUpdated = { [weak self] point in
            self?.updateHover(at: point)
        }
        container.onDragExited = { [weak self] in
            self?.session.hoveredIndex = nil
        }
        container.onDrop = { [weak self] urls, point in
            self?.handleDrop(urls, at: point) ?? false
        }

        self.panel = panel
        self.contentView = container
    }

    private func panelSize() -> CGSize {
        let radius = CGFloat(model?.settings.donutRadius ?? 150)
        let side = radius * 2 + 124
        return CGSize(width: side, height: side)
    }

    func show(at point: CGPoint) {
        guard let model else { return }
        hideTask?.cancel()
        hideTask = nil
        ensurePanel()
        guard let panel else { return }

        session.files = []
        session.profile = model.profile(for: [])
        session.face = .front
        session.hoveredIndex = nil
        session.phase = .browsing
        session.flipAngle = 0
        refreshSlices()

        let size = panelSize()
        var origin = CGPoint(x: point.x - size.width / 2, y: point.y - size.height / 2)
        let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main
        if let visible = screen?.visibleFrame {
            origin.x = min(max(origin.x, visible.minX), max(visible.minX, visible.maxX - size.width))
            origin.y = min(max(origin.y, visible.minY), max(visible.minY, visible.maxY - size.height))
        }
        panel.setFrame(CGRect(origin: origin, size: size), display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.14
            panel.animator().alphaValue = 1
        }
        session.isVisible = true
    }

    func hide() {
        hideTask?.cancel()
        hideTask = nil
        jobWatchTask?.cancel()
        jobWatchTask = nil
        session.isVisible = false
        session.phase = .browsing
        session.hoveredIndex = nil
        session.files = []
        session.flipAngle = 0
        panel?.orderOut(nil)
    }

    private func scheduleHide(after seconds: Double) {
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            guard let self, self.session.phase == .browsing else { return }
            self.hide()
        }
    }

    // MARK: - Slices & hover

    private func refreshSlices() {
        guard let model, let profile = session.profile else { return }
        session.slices = model.slices(for: profile, face: session.face, files: session.files)
        session.profileName = model.displayName(for: profile)
    }

    private func layout(for point: CGPoint) -> DonutLayout {
        let radius = CGFloat(model?.settings.donutRadius ?? 150)
        let holeRatio = CGFloat(model?.settings.holeRatio ?? 0.42)
        let size = panel?.frame.size ?? panelSize()
        return DonutLayout(
            sliceCount: max(session.slices.count, 1),
            outerRadius: radius,
            holeRatio: holeRatio,
            center: CGPoint(x: size.width / 2, y: size.height / 2)
        )
    }

    private func updateHover(at point: CGPoint) {
        let hit = layout(for: point).hitTest(point)
        var newIndex: Int?
        if case .slice(let index) = hit, index < session.slices.count, session.slices[index].isAvailable {
            newIndex = index
        }
        if newIndex != session.hoveredIndex {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.75)) {
                session.hoveredIndex = newIndex
            }
        }
    }

    // MARK: - Drop handling

    private func handleDragEntered(_ urls: [URL], at point: CGPoint) {
        guard let model, !urls.isEmpty else { return }
        session.files = urls
        let profile = model.profile(for: urls)
        if session.profile?.id != profile.id {
            session.profile = profile
            session.face = .front
        }
        refreshSlices()
        updateHover(at: point)
    }

    private func handleDrop(_ urls: [URL], at point: CGPoint) -> Bool {
        updateHover(at: point)
        guard let model else { return false }
        guard let index = session.hoveredIndex, index < session.slices.count else { return false }
        let slice = session.slices[index]
        guard slice.isAvailable else { return false }
        let files = urls.isEmpty ? session.files : urls
        guard !files.isEmpty else { return false }

        let jobID = model.convert(inputs: files, preset: slice.preset)
        session.hoveredIndex = nil
        session.phase = .converting(0)
        watchJob(jobID)
        return true
    }

    private func watchJob(_ id: UUID) {
        jobWatchTask?.cancel()
        jobWatchTask = Task { [weak self] in
            guard let self, let model = self.model else { return }
            while !Task.isCancelled {
                if let job = model.queue.job(id: id) {
                    if job.isFinished {
                        let success = job.state == .succeeded
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                            self.session.phase = .finished(success)
                        }
                        let seconds = model.settings.progressRingSeconds
                        let delay = seconds <= 0 ? 3.0 : max(2.0, min(Double(seconds), 5.0))
                        try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                        guard !Task.isCancelled else { return }
                        if case .finished = self.session.phase {
                            self.hide()
                        }
                        return
                    } else {
                        self.session.phase = .converting(job.progress)
                    }
                }
                try? await Task.sleep(nanoseconds: 60_000_000)
            }
        }
    }

    // MARK: - Flip

    func flip() {
        guard session.phase == .browsing, session.isVisible else { return }
        withAnimation(.easeIn(duration: 0.13)) {
            session.flipAngle = 90
        }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 130_000_000)
            guard let self else { return }
            self.session.face = self.session.face == .front ? .back : .front
            self.refreshSlices()
            self.session.hoveredIndex = nil
            self.session.flipAngle = -90
            withAnimation(.easeOut(duration: 0.16)) {
                self.session.flipAngle = 0
            }
        }
    }

    // MARK: - Global gesture

    private func handle(_ event: GlobalInputMonitor.Event) {
        guard let model else { return }
        switch event {
        case .mouseDown(let point, _):
            isPressed = true
            pressPoint = point
            draggedFarEnough = false
            shownByGesture = false

        case .mouseDragged(let point, let flags):
            guard isPressed else { return }
            let distance = hypot(point.x - pressPoint.x, point.y - pressPoint.y)
            if distance > dragThreshold { draggedFarEnough = true }
            if !shownByGesture,
               model.settings.gesturesEnabled,
               draggedFarEnough,
               !session.isVisible,
               model.settings.triggerModifier.isHeld(in: flags) {
                shownByGesture = true
                show(at: point)
            }

        case .flagsChanged(let flags):
            guard isPressed,
                  !shownByGesture,
                  !session.isVisible,
                  model.settings.gesturesEnabled,
                  model.settings.allowLateModifier,
                  draggedFarEnough else { return }
            if model.settings.triggerModifier.isHeld(in: flags) {
                shownByGesture = true
                show(at: NSEvent.mouseLocation)
            }

        case .mouseUp:
            isPressed = false
            if shownByGesture {
                shownByGesture = false
                if session.phase == .browsing {
                    scheduleHide(after: 0.12)
                }
            }

        case .scrollWheel(let deltaY):
            guard session.isVisible, session.phase == .browsing,
                  model.settings.flipWithWheel, abs(deltaY) > 0.8 else { return }
            flip()

        case .keyDown(let keyCode):
            guard session.isVisible else { return }
            if keyCode == 48 { // Tab
                if model.settings.flipWithTab, session.phase == .browsing {
                    flip()
                }
            } else if keyCode == 53 { // Esc
                hide()
            }
        }
    }
}
#endif
