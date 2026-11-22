import AppKit
import AVFoundation

/// Live level history for the meter in Calibration. Only updated while visible.
final class LiveMeter: ObservableObject {
    static let shared = LiveMeter()
    @Published private(set) var levels: [Double] = Array(repeating: 0, count: 150)
    var isActive = false
    func push(_ v: Double) {
        levels.removeFirst()
        levels.append(v)
    }
}

/// Connects the motion sensor to the tap detector, classifies gestures, filters out accidental
/// taps, and runs the assigned action.
final class TapEngine {
    static let shared = TapEngine()

    private let detector = TapDetector()
    private lazy var sensor = MotionSensor { [weak self] x, y, z, t in
        self?.detector.process(x: x, y: y, z: z, time: t)
    }

    private var lastKeyTime: TimeInterval = 0
    private var lastClickTime: TimeInterval = 0
    private var monitors: [Any] = []
    private var scheduleTimer: Timer?
    private var lastScheduledProfile: UUID?

    /// Calibration listens to every spike while it runs.
    var peakSink: ((Double, SIMD3<Double>) -> Void)?
    /// Receives raw tap sequences instead of running actions (knock recording, side teaching).
    var sequenceSink: (([TapDetector.Tap]) -> Void)? { didSet { applyConfig() } }
    /// Receives recognized gestures instead of running actions (test mode).
    var gestureSink: ((Gesture) -> Void)? { didSet { applyConfig() } }

    private init() {
        detector.onSequence = { [weak self] taps in
            DispatchQueue.main.async { self?.handleSequence(taps) }
        }
        detector.onHold = { [weak self] time in
            DispatchQueue.main.async { self?.handleGesture(.tapAndHold, firstTapTime: time) }
        }
        detector.onPeak = { [weak self] amp, dir, _ in
            guard let self, self.peakSink != nil else { return }
            DispatchQueue.main.async { self.peakSink?(amp, dir) }
        }
        detector.onLevel = { level in
            guard LiveMeter.shared.isActive else { return }
            DispatchQueue.main.async { LiveMeter.shared.push(level) }
        }
    }

    func start() {
        applyConfig()
        installMonitors()
        let ok = sensor.start()
        AppState.shared.sensorAvailable = ok
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.detector.reset()
            self?.sensor.restart()
        }
        nc.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.detector.reset()
        }
        scheduleTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in self?.checkSchedules() }
        checkSchedules()
    }

    func applyConfig() {
        let s = AppState.shared
        let assigned = s.assignedGestures
        var c = TapDetector.Config()
        c.threshold = s.threshold
        c.maxGap = s.tapWindow
        c.holdThreshold = s.holdThreshold

        var maxCount = 2
        if assigned.contains(.tripleTap) { maxCount = 3 }
        if let k = s.knock, assigned.contains(.knock) {
            maxCount = max(maxCount, k.tapCount)
            c.maxGap = max(c.maxGap, (k.intervals.max() ?? 0) * 1.35)
        }
        if gestureSink != nil { maxCount = max(maxCount, 3) }
        if sequenceSink != nil { maxCount = 6; c.maxGap = max(c.maxGap, 0.9) }
        c.maxCount = maxCount
        c.holdEnabled = assigned.contains(.tapAndHold) || gestureSink != nil
        detector.config = c
    }

    /// Typing and trackpad clicks shake the Mac too; remember when they happen.
    func installMonitors() {
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors.removeAll()
        let keys: NSEvent.EventTypeMask = [.keyDown]
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .leftMouseUp, .otherMouseDown, .pressure]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: keys, handler: { [weak self] e in self?.lastKeyTime = e.timestamp }) { monitors.append(m) }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: clicks, handler: { [weak self] e in self?.lastClickTime = e.timestamp }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: keys, handler: { [weak self] e in self?.lastKeyTime = e.timestamp; return e }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: clicks, handler: { [weak self] e in self?.lastClickTime = e.timestamp; return e }) { monitors.append(m) }
    }

    // MARK: - Recognition

    private func overlapsInput(_ firstTapTime: TimeInterval) -> Bool {
        if AppState.shared.ignoreWhileTyping && lastKeyTime >= firstTapTime - 0.3 { return true }
        return lastClickTime >= firstTapTime - 0.15
    }

    private func handleSequence(_ taps: [TapDetector.Tap]) {
        guard let first = taps.first else { return }
        if let sink = sequenceSink { sink(taps); return }
        if overlapsInput(first.time) { return }

        // The one-hand menu takes over taps while it's open.
        if ScanMenu.shared.isOpen {
            if taps.count == 1 { ScanMenu.shared.select() } else { ScanMenu.shared.close() }
            return
        }

        let s = AppState.shared
        let assigned = gestureSink != nil ? Set(Gesture.allCases) : s.assignedGestures
        var gesture: Gesture?
        if let k = s.knock, assigned.contains(.knock), k.matches(taps.map(\.time)) {
            gesture = .knock
        } else {
            switch taps.count {
            case 1: gesture = .singleTap
            case 2:
                gesture = .doubleTap
                if let model = s.sideModel, assigned.contains(.leftDoubleTap) || assigned.contains(.rightDoubleTap) {
                    var avg = taps.map(\.direction).reduce(SIMD3<Double>(0, 0, 0), +) / Double(taps.count)
                    avg /= max(1e-9, (avg * avg).sum().squareRoot())
                    if let side = model.classify(avg), assigned.contains(side) { gesture = side }
                }
            case 3: gesture = .tripleTap
            default: gesture = nil
            }
        }
        guard let gesture else { return }
        handleGesture(gesture, firstTapTime: first.time, alreadyFiltered: true)
    }

    private func handleGesture(_ gesture: Gesture, firstTapTime: TimeInterval, alreadyFiltered: Bool = false) {
        if !alreadyFiltered {
            if sequenceSink != nil { return }
            if overlapsInput(firstTapTime) { return }
        }
        if let sink = gestureSink { sink(gesture); return }
        let s = AppState.shared
        guard s.isListening else { return }
        let bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let config = s.resolvedAction(for: gesture, bundleID: bundleID)
        guard config.kind != .none else { return }
        if let reason = SmartPause.reason(for: config) {
            s.smartPauseReason = reason
            return
        }
        s.smartPauseReason = nil
        run(config, gesture: gesture)
    }

    /// Runs the action for a gesture in the active profile (used by "Try it" and URL commands).
    func trigger(_ gesture: Gesture) {
        let config = AppState.shared.resolvedAction(for: gesture, bundleID: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
        guard config.kind != .none else { return }
        run(config, gesture: gesture)
    }

    func run(_ config: ActionConfig, gesture: Gesture?) {
        let s = AppState.shared
        Feedback.recognized()
        s.flashMenuBar()
        if let gesture { s.lastTrigger = (gesture, config.displayTitle, Date()) }
        StatsStore.shared.record(gesture: gesture, config: config)
        WidgetBridge.shared.update()
        if s.accessibilityMode && s.speakActions { Speech.say(config.displayTitle) }
        ActionRunner.perform(config) { feedback in
            guard s.showConfirmation, let feedback else { return }
            HUD.shared.show(symbol: feedback.symbol, text: feedback.text, caption: gesture?.shortTitle ?? "Tapwise",
                            large: s.accessibilityMode && s.largeConfirmation)
        }
    }

    // MARK: - Profile schedules

    func checkSchedules() {
        let s = AppState.shared
        let now = Date()
        let scheduled = s.profiles.first { $0.schedule.contains(now) }?.id
        defer { lastScheduledProfile = scheduled }
        guard scheduled != lastScheduledProfile else { return }
        if let scheduled {
            s.activate(scheduled)
        } else if let previous = lastScheduledProfile, s.activeProfileID == previous {
            s.activate(s.profiles[0].id)
        }
    }
}

/// Sound, trackpad haptic, and spoken feedback.
enum Feedback {
    static func recognized() {
        let s = AppState.shared
        if s.haptic { NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now) }
        if s.playSound { NSSound(named: s.soundName)?.play() }
    }
}

enum Speech {
    private static let synth = AVSpeechSynthesizer()
    static func say(_ text: String) {
        synth.stopSpeaking(at: .immediate)
        synth.speak(AVSpeechUtterance(string: text))
    }
}
