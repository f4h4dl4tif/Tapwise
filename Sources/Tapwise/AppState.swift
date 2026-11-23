import AppKit
import ServiceManagement

/// Learned direction of left-side and right-side taps (unit vectors).
struct SideModel: Codable, Equatable {
    var left: [Double]
    var right: [Double]
    var leftVector: SIMD3<Double> { SIMD3(left[0], left[1], left[2]) }
    var rightVector: SIMD3<Double> { SIMD3(right[0], right[1], right[2]) }

    /// Returns the side whose direction is clearly closer, or nil when it's ambiguous.
    func classify(_ d: SIMD3<Double>) -> Gesture? {
        let dl = ((d - leftVector) * (d - leftVector)).sum().squareRoot()
        let dr = ((d - rightVector) * (d - rightVector)).sum().squareRoot()
        let sep = ((leftVector - rightVector) * (leftVector - rightVector)).sum().squareRoot()
        guard abs(dl - dr) > sep * 0.25 else { return nil }
        return dl < dr ? .leftDoubleTap : .rightDoubleTap
    }
}

/// All user settings plus live status, persisted to UserDefaults.
final class AppState: ObservableObject {
    static let shared = AppState()
    private let defaults = UserDefaults.standard
    /// Set while applying synced settings so they aren't uploaded straight back.
    var isApplyingRemote = false

    // Core
    @Published var enabled: Bool { didSet { set(enabled, "enabled") } }
    @Published var pausedUntil: Date? { didSet { defaults.set(pausedUntil, forKey: "pausedUntil"); changed(sync: false) } }
    @Published var profiles: [Profile] { didSet { save(profiles, "profiles") } }
    @Published var activeProfileID: UUID { didSet { defaults.set(activeProfileID.uuidString, forKey: "activeProfileID"); changed() } }

    // Detection
    @Published var threshold: Double { didSet { set(threshold, "threshold", sync: false) } }
    @Published var tapWindow: Double { didSet { set(tapWindow, "tapWindow") } }
    @Published var holdThreshold: Double { didSet { set(holdThreshold, "holdThreshold", sync: false) } }
    @Published var knock: KnockPattern? { didSet { save(knock, "knock") } }
    @Published var sideModel: SideModel? { didSet { save(sideModel, "sideModel", sync: false) } }

    // Feedback
    @Published var showConfirmation: Bool { didSet { set(showConfirmation, "showConfirmation") } }
    @Published var playSound: Bool { didSet { set(playSound, "playSound") } }
    @Published var soundName: String { didSet { set(soundName, "soundName") } }
    @Published var haptic: Bool { didSet { set(haptic, "haptic") } }

    // Smart pause
    @Published var ignoreWhileTyping: Bool { didSet { set(ignoreWhileTyping, "ignoreWhileTyping") } }
    @Published var pauseDuringCalls: Bool { didSet { set(pauseDuringCalls, "pauseDuringCalls") } }
    @Published var pauseWhilePresenting: Bool { didSet { set(pauseWhilePresenting, "pauseWhilePresenting") } }
    @Published var pauseInFullScreen: Bool { didSet { set(pauseInFullScreen, "pauseInFullScreen") } }

    // Accessibility
    @Published var accessibilityMode: Bool { didSet { set(accessibilityMode, "accessibilityMode") } }
    @Published var speakActions: Bool { didSet { set(speakActions, "speakActions") } }
    @Published var largeConfirmation: Bool { didSet { set(largeConfirmation, "largeConfirmation") } }
    @Published var scanItems: [ActionConfig] { didSet { save(scanItems, "scanItems") } }
    @Published var scanInterval: Double { didSet { set(scanInterval, "scanInterval") } }

    // Other
    @Published var weatherCity: String { didSet { set(weatherCity, "weatherCity") } }
    @Published var iCloudSync: Bool { didSet { set(iCloudSync, "iCloudSync", sync: false); SyncManager.shared.syncSettingChanged() } }
    @Published var hasCalibrated: Bool { didSet { set(hasCalibrated, "hasCalibrated", sync: false) } }
    @Published var hasOnboarded: Bool { didSet { set(hasOnboarded, "hasOnboarded", sync: false) } }
    /// Liquid Glass look for buttons and floating panels (macOS 26+). Off by default.
    @Published var glassTheme: Bool { didSet { set(glassTheme, "glassTheme", sync: false) } }
    /// The glass theme is on and this Mac can draw Liquid Glass.
    var useGlass: Bool { glassTheme && GlassTheme.available }

    // Live status (not persisted)
    @Published var accessibilityGranted = AXIsProcessTrusted()
    @Published var screenRecordingGranted = CGPreflightScreenCaptureAccess()
    @Published var sensorAvailable = MotionSensor.isAvailable
    @Published var lastTrigger: (gesture: Gesture, title: String, date: Date)?
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled
    @Published var smartPauseReason: String?
    @Published var compatibility: CompatibilityReport?
    @Published var currentFocus: String?
    /// Briefly true after a tap runs an action; the menu bar icon shows a checkmark.
    @Published var flash = false
    private var flashWork: DispatchWorkItem?

    func flashMenuBar() {
        flash = true
        flashWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.flash = false }
        flashWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9, execute: w)
    }

    static let defaultThreshold = 0.06
    static let soundNames = ["Tink", "Pop", "Glass", "Ping", "Purr", "Morse", "Bottle", "Frog", "Funk", "Hero", "Submarine", "Blow", "Sosumi", "Basso"]

    private init() {
        defaults.register(defaults: [
            "enabled": true, "threshold": AppState.defaultThreshold, "tapWindow": 0.45, "holdThreshold": 0.004,
            "showConfirmation": true, "playSound": true, "soundName": "Tink", "haptic": true,
            "ignoreWhileTyping": true, "pauseDuringCalls": false, "pauseWhilePresenting": false, "pauseInFullScreen": false,
            "speakActions": true, "largeConfirmation": true, "scanInterval": 1.5,
        ])
        enabled = defaults.bool(forKey: "enabled")
        pausedUntil = defaults.object(forKey: "pausedUntil") as? Date
        threshold = defaults.double(forKey: "threshold")
        tapWindow = defaults.double(forKey: "tapWindow")
        holdThreshold = defaults.double(forKey: "holdThreshold")
        knock = AppState.load("knock")
        sideModel = AppState.load("sideModel")
        showConfirmation = defaults.bool(forKey: "showConfirmation")
        playSound = defaults.bool(forKey: "playSound")
        soundName = defaults.string(forKey: "soundName") ?? "Tink"
        haptic = defaults.bool(forKey: "haptic")
        ignoreWhileTyping = defaults.bool(forKey: "ignoreWhileTyping")
        pauseDuringCalls = defaults.bool(forKey: "pauseDuringCalls")
        pauseWhilePresenting = defaults.bool(forKey: "pauseWhilePresenting")
        pauseInFullScreen = defaults.bool(forKey: "pauseInFullScreen")
        accessibilityMode = defaults.bool(forKey: "accessibilityMode")
        speakActions = defaults.bool(forKey: "speakActions")
        largeConfirmation = defaults.bool(forKey: "largeConfirmation")
        scanInterval = defaults.double(forKey: "scanInterval")
        scanItems = AppState.load("scanItems") ?? [.playPause, .volumeUp, .volumeDown, .nextTrack, .screenshotClipboard, .lockScreen].map { ActionConfig(kind: $0) }
        weatherCity = defaults.string(forKey: "weatherCity") ?? ""
        iCloudSync = defaults.bool(forKey: "iCloudSync")
        hasCalibrated = defaults.bool(forKey: "hasCalibrated")
        hasOnboarded = defaults.bool(forKey: "hasOnboarded")
        glassTheme = defaults.bool(forKey: "glassTheme")   // missing key → false

        var loaded: [Profile] = AppState.load("profiles") ?? Profile.defaults()
        if defaults.data(forKey: "profiles") == nil {
            // Migrate settings from version 1.0 (one double tap and one triple tap).
            if let d: ActionConfig = AppState.load("doubleTap") { loaded[0].actions[Gesture.doubleTap.rawValue] = d }
            if let t: ActionConfig = AppState.load("tripleTap") { loaded[0].actions[Gesture.tripleTap.rawValue] = t }
        }
        if loaded.isEmpty { loaded = Profile.defaults() }
        profiles = loaded
        let savedActive = defaults.string(forKey: "activeProfileID").flatMap(UUID.init(uuidString:))
        activeProfileID = loaded.contains { $0.id == savedActive } ? savedActive! : loaded[0].id
        if let until = pausedUntil, until < Date() { pausedUntil = nil }
    }

    // MARK: Profiles & actions

    var activeProfile: Profile { profiles.first { $0.id == activeProfileID } ?? profiles[0] }

    func profileIndex(_ id: UUID) -> Int? { profiles.firstIndex { $0.id == id } }

    func activate(_ id: UUID) { if activeProfileID != id, profileIndex(id) != nil { activeProfileID = id } }

    func activate(named name: String) -> Bool {
        guard let p = profiles.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame || $0.id.uuidString == name }) else { return false }
        activate(p.id)
        return true
    }

    /// The action that runs for a gesture right now, honoring per-app rules.
    func resolvedAction(for g: Gesture, bundleID: String?) -> ActionConfig {
        let p = activeProfile
        if let bundleID, let rule = p.appRules.first(where: { $0.bundleID == bundleID }),
           let c = rule.actions[g.rawValue], c.kind != .none {
            return c
        }
        return p.action(for: g)
    }

    /// Gestures with an action somewhere in the active profile.
    var assignedGestures: Set<Gesture> {
        let p = activeProfile
        var set = Set(Gesture.allCases.filter { p.action(for: $0).kind != .none })
        for rule in p.appRules {
            for (key, c) in rule.actions where c.kind != .none { if let g = Gesture(rawValue: key) { set.insert(g) } }
        }
        if knock == nil { set.remove(.knock) }
        if sideModel == nil { set.remove(.leftDoubleTap); set.remove(.rightDoubleTap) }
        return set
    }

    // MARK: Pause

    var isPaused: Bool {
        guard let until = pausedUntil else { return false }
        if until < Date() { DispatchQueue.main.async { self.pausedUntil = nil }; return false }
        return true
    }

    var isListening: Bool { enabled && !isPaused && sensorAvailable }

    func pause(minutes: Int?) {
        pausedUntil = minutes.map { Date().addingTimeInterval(TimeInterval($0 * 60)) } ?? .distantFuture
    }

    func resume() { pausedUntil = nil; enabled = true }

    func toggleListening() { if isListening { enabled = false } else { resume() } }

    // MARK: System

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch { NSLog("Tapwise login item error: \(error)") }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func refreshPermissions() {
        let ax = AXIsProcessTrusted()
        if ax != accessibilityGranted { accessibilityGranted = ax }
        let sr = CGPreflightScreenCaptureAccess()
        if sr != screenRecordingGranted { screenRecordingGranted = sr }
    }

    // MARK: Persistence

    /// Pushes changes to the detector, widget, and sync.
    func changed(sync: Bool = true) {
        TapEngine.shared.applyConfig()
        WidgetBridge.shared.update()
        if sync && !isApplyingRemote { SyncManager.shared.localSettingsChanged() }
    }

    private func set(_ value: Any, _ key: String, sync: Bool = true) {
        defaults.set(value, forKey: key)
        changed(sync: sync)
    }

    private func save<T: Encodable>(_ value: T?, _ key: String, sync: Bool = true) {
        if let value { defaults.set(try? JSONEncoder().encode(value), forKey: key) } else { defaults.removeObject(forKey: key) }
        changed(sync: sync)
    }

    static func load<T: Decodable>(_ key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
