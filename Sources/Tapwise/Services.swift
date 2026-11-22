import AppKit
import WidgetKit

enum AppFiles {
    static var supportDir: URL {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Tapwise")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}

// MARK: - Stats

struct StatEntry: Codable {
    var date: Date
    var gesture: String?
    var kind: ActionKind
}

final class StatsStore: ObservableObject {
    static let shared = StatsStore()
    @Published private(set) var entries: [StatEntry] = []
    private let url = AppFiles.supportDir.appendingPathComponent("stats.json")
    private var saveWork: DispatchWorkItem?

    private init() {
        if let data = try? Data(contentsOf: url), let e = try? JSONDecoder().decode([StatEntry].self, from: data) { entries = e }
    }

    func record(gesture: Gesture?, config: ActionConfig) {
        entries.append(StatEntry(date: Date(), gesture: gesture?.rawValue, kind: config.kind))
        if entries.count > 20000 { entries.removeFirst(entries.count - 20000) }
        scheduleSave()
    }

    func reset() { entries.removeAll(); scheduleSave() }

    private func scheduleSave() {
        saveWork?.cancel()
        let snapshot = entries, url = url
        let w = DispatchWorkItem { try? JSONEncoder().encode(snapshot).write(to: url, options: .atomic) }
        saveWork = w
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 2, execute: w)
    }

    func count(since date: Date) -> Int { entries.reduce(0) { $0 + ($1.date >= date ? 1 : 0) } }
    func secondsSaved(since date: Date = .distantPast) -> Double {
        entries.reduce(0) { $0 + ($1.date >= date ? $1.kind.secondsSaved : 0) }
    }
    var todayCount: Int { count(since: Calendar.current.startOfDay(for: Date())) }

    /// Taps per day for the last `days` days, oldest first.
    func daily(_ days: Int) -> [(day: Date, count: Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var buckets: [Date: Int] = [:]
        for e in entries { buckets[cal.startOfDay(for: e.date), default: 0] += 1 }
        return (0..<days).reversed().map { offset in
            let d = cal.date(byAdding: .day, value: -offset, to: today)!
            return (d, buckets[d] ?? 0)
        }
    }

    func topActions(_ n: Int) -> [(kind: ActionKind, count: Int)] {
        Dictionary(grouping: entries, by: \.kind).map { ($0.key, $0.value.count) }.sorted { $0.1 > $1.1 }.prefix(n).map { $0 }
    }

    func gestureCounts() -> [(gesture: Gesture, count: Int)] {
        Dictionary(grouping: entries.compactMap { $0.gesture.flatMap(Gesture.init(rawValue:)) }, by: { $0 })
            .map { ($0.key, $0.value.count) }.sorted { $0.1 > $1.1 }
    }
}

// MARK: - Settings import / export / iCloud Drive sync

struct SettingsSnapshot: Codable {
    var version = 2
    var deviceID: String
    var deviceName: String
    var savedAt: Date
    var profiles: [Profile]
    var activeProfileID: UUID?
    var tapWindow: Double?
    var knock: KnockPattern?
    var showConfirmation: Bool?
    var playSound: Bool?
    var soundName: String?
    var haptic: Bool?
    var ignoreWhileTyping: Bool?
    var pauseDuringCalls: Bool?
    var pauseWhilePresenting: Bool?
    var pauseInFullScreen: Bool?
    var accessibilityMode: Bool?
    var speakActions: Bool?
    var largeConfirmation: Bool?
    var scanItems: [ActionConfig]?
    var scanInterval: Double?
    var weatherCity: String?
    // Calibration is specific to each Mac, so it's only included in file exports.
    var threshold: Double?
    var holdThreshold: Double?
    var sideModel: SideModel?
}

final class SyncManager: ObservableObject {
    static let shared = SyncManager()
    @Published var status = ""
    private var uploadWork: DispatchWorkItem?
    private var pollTimer: Timer?
    private var lastSeenRemote: Date?

    let deviceID: String = {
        if let id = UserDefaults.standard.string(forKey: "deviceID") { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: "deviceID")
        return id
    }()

    static var iCloudDriveRoot: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs")
    }
    var iCloudAvailable: Bool { FileManager.default.fileExists(atPath: SyncManager.iCloudDriveRoot.path) }
    private var syncFile: URL { SyncManager.iCloudDriveRoot.appendingPathComponent("Tapwise/Tapwise Settings.json") }

    func snapshot(includeCalibration: Bool) -> SettingsSnapshot {
        let s = AppState.shared
        return SettingsSnapshot(
            deviceID: deviceID, deviceName: Host.current().localizedName ?? "Mac", savedAt: Date(),
            profiles: s.profiles, activeProfileID: s.activeProfileID, tapWindow: s.tapWindow, knock: s.knock,
            showConfirmation: s.showConfirmation, playSound: s.playSound, soundName: s.soundName, haptic: s.haptic,
            ignoreWhileTyping: s.ignoreWhileTyping, pauseDuringCalls: s.pauseDuringCalls,
            pauseWhilePresenting: s.pauseWhilePresenting, pauseInFullScreen: s.pauseInFullScreen,
            accessibilityMode: s.accessibilityMode, speakActions: s.speakActions, largeConfirmation: s.largeConfirmation,
            scanItems: s.scanItems, scanInterval: s.scanInterval, weatherCity: s.weatherCity,
            threshold: includeCalibration ? s.threshold : nil,
            holdThreshold: includeCalibration ? s.holdThreshold : nil,
            sideModel: includeCalibration ? s.sideModel : nil)
    }

    func apply(_ snap: SettingsSnapshot) {
        let s = AppState.shared
        s.isApplyingRemote = true
        defer { s.isApplyingRemote = false }
        if !snap.profiles.isEmpty { s.profiles = snap.profiles }
        if let id = snap.activeProfileID, s.profileIndex(id) != nil { s.activeProfileID = id } else { s.activeProfileID = s.profiles[0].id }
        if let v = snap.tapWindow { s.tapWindow = v }
        s.knock = snap.knock ?? s.knock
        if let v = snap.showConfirmation { s.showConfirmation = v }
        if let v = snap.playSound { s.playSound = v }
        if let v = snap.soundName { s.soundName = v }
        if let v = snap.haptic { s.haptic = v }
        if let v = snap.ignoreWhileTyping { s.ignoreWhileTyping = v }
        if let v = snap.pauseDuringCalls { s.pauseDuringCalls = v }
        if let v = snap.pauseWhilePresenting { s.pauseWhilePresenting = v }
        if let v = snap.pauseInFullScreen { s.pauseInFullScreen = v }
        if let v = snap.accessibilityMode { s.accessibilityMode = v }
        if let v = snap.speakActions { s.speakActions = v }
        if let v = snap.largeConfirmation { s.largeConfirmation = v }
        if let v = snap.scanItems { s.scanItems = v }
        if let v = snap.scanInterval { s.scanInterval = v }
        if let v = snap.weatherCity { s.weatherCity = v }
        if let v = snap.threshold { s.threshold = v }
        if let v = snap.holdThreshold { s.holdThreshold = v }
        if let v = snap.sideModel { s.sideModel = v }
    }

    private static func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }
    private static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    // File export / import

    func exportToFile() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Tapwise Settings.json"
        panel.allowedContentTypes = [.json]
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try SyncManager.encoder().encode(snapshot(includeCalibration: true)).write(to: url, options: .atomic)
            status = "Exported to \(url.lastPathComponent)"
        } catch { status = "Export failed: \(error.localizedDescription)" }
    }

    func importFromFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let snap = try SyncManager.decoder().decode(SettingsSnapshot.self, from: Data(contentsOf: url))
            apply(snap)
            status = "Imported settings from \(snap.deviceName)"
        } catch { status = "That file isn't a Tapwise settings file." }
    }

    // iCloud Drive

    func start() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in self?.pullIfNewer() }
        syncSettingChanged()
    }

    func syncSettingChanged() {
        guard AppState.shared.iCloudSync else { status = "Sync is off"; return }
        guard iCloudAvailable else { status = "iCloud Drive isn't turned on for this Mac."; return }
        if !pullIfNewer() { upload() }
    }

    func localSettingsChanged() {
        guard AppState.shared.iCloudSync, iCloudAvailable else { return }
        uploadWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.upload() }
        uploadWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: w)
    }

    private func upload() {
        do {
            try FileManager.default.createDirectory(at: syncFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            let snap = snapshot(includeCalibration: false)
            try SyncManager.encoder().encode(snap).write(to: syncFile, options: .atomic)
            lastSeenRemote = snap.savedAt
            status = "Synced \(Date().formatted(date: .omitted, time: .shortened))"
        } catch { status = "Couldn't write to iCloud Drive: \(error.localizedDescription)" }
    }

    /// Imports the iCloud copy when another Mac saved it more recently. Returns true if it did.
    @discardableResult
    private func pullIfNewer() -> Bool {
        guard AppState.shared.iCloudSync, iCloudAvailable,
              let data = try? Data(contentsOf: syncFile),
              let snap = try? SyncManager.decoder().decode(SettingsSnapshot.self, from: data) else { return false }
        guard snap.deviceID != deviceID, snap.savedAt > (lastSeenRemote ?? .distantPast) else { return false }
        lastSeenRemote = snap.savedAt
        apply(snap)
        status = "Updated from \(snap.deviceName) \(snap.savedAt.formatted(date: .omitted, time: .shortened))"
        return true
    }
}

// MARK: - Widget bridge

/// Writes a small status file the widget reads, and asks WidgetKit to refresh.
final class WidgetBridge {
    static let shared = WidgetBridge()
    private var work: DispatchWorkItem?

    struct State: Codable {
        var listening: Bool
        var status: String
        var profileName: String
        var profileSymbol: String
        var profiles: [P]
        var todayCount: Int
        var updated: Date
        struct P: Codable { var id: String; var name: String; var symbol: String; var active: Bool }
    }

    func update() {
        work?.cancel()
        let w = DispatchWorkItem { self.write() }
        work = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: w)
    }

    private func write() {
        let s = AppState.shared
        let status: String
        if !s.sensorAvailable { status = "Unavailable" }
        else if !s.enabled { status = "Off" }
        else if s.isPaused { status = "Paused" }
        else { status = "Listening" }
        let p = s.activeProfile
        let state = State(listening: s.isListening, status: status, profileName: p.name, profileSymbol: p.symbol,
                          profiles: s.profiles.map { .init(id: $0.id.uuidString, name: $0.name, symbol: $0.symbol, active: $0.id == p.id) },
                          todayCount: StatsStore.shared.todayCount, updated: Date())
        let url = AppFiles.supportDir.appendingPathComponent("widget.json")
        try? JSONEncoder().encode(state).write(to: url, options: .atomic)
        WidgetCenter.shared.reloadAllTimelines()
        if #available(macOS 26.0, *) { ControlCenter.shared.reloadAllControls() }
    }
}

// MARK: - Compatibility check

struct CompatibilityReport {
    enum Status { case supported, intel, desktop, noSensor }
    var status: Status
    var modelName: String
    var chip: String
    var identifier: String
    var osVersion: String

    var title: String {
        switch status {
        case .supported: return "Your Mac is supported"
        case .intel: return "Intel Macs aren't supported"
        case .desktop: return "Desktop Macs aren't supported"
        case .noSensor: return "Motion sensor not found"
        }
    }

    var message: String {
        switch status {
        case .supported: return "\(modelName) with \(chip) has the motion sensor Tapwise needs."
        case .intel: return "Tapwise uses the motion sensor in Apple silicon MacBooks. This Mac has an Intel processor."
        case .desktop: return "Tapwise needs the motion sensor built into Apple silicon MacBooks. A \(modelName) doesn't have one."
        case .noSensor: return "This \(modelName) didn't report a motion sensor. Restart your Mac and open Tapwise again; if it still isn't found, this model isn't supported."
        }
    }

    static func run() -> CompatibilityReport {
        func sysctl(_ name: String) -> String {
            var size = 0
            sysctlbyname(name, nil, &size, nil, 0)
            var buf = [CChar](repeating: 0, count: max(size, 1))
            sysctlbyname(name, &buf, &size, nil, 0)
            return String(cString: buf)
        }
        var arm: Int32 = 0
        var len = MemoryLayout<Int32>.size
        sysctlbyname("hw.optional.arm64", &arm, &len, nil, 0)
        let identifier = sysctl("hw.model")
        var modelName = "Mac", chip = arm == 1 ? "Apple silicon" : "Intel"
        if let out = SystemHelpers.run("/usr/sbin/system_profiler", ["SPHardwareDataType", "-json"], wait: true),
           let json = try? JSONSerialization.jsonObject(with: Data(out.utf8)) as? [String: Any],
           let hw = (json["SPHardwareDataType"] as? [[String: Any]])?.first {
            modelName = hw["machine_name"] as? String ?? modelName
            chip = hw["chip_type"] as? String ?? chip
        }
        let isLaptop = modelName.contains("MacBook") || SystemHelpers.batteryDescription().text != "Power adapter"
        let status: Status
        if MotionSensor.isAvailable { status = .supported }
        else if arm != 1 { status = .intel }
        else if !isLaptop { status = .desktop }
        else { status = .noSensor }
        return CompatibilityReport(status: status, modelName: modelName, chip: chip, identifier: identifier,
                                   osVersion: ProcessInfo.processInfo.operatingSystemVersionString)
    }
}

// MARK: - Focus

/// Reads the current Focus from the system's Do Not Disturb database. This needs Full Disk Access;
/// without it, a Shortcuts automation that opens tapwise://profile/<name> does the same job.
final class FocusWatcher {
    static let shared = FocusWatcher()
    private var timer: Timer?
    private var lastFocus: String?
    private var profileSetByFocus: UUID?

    private var dbDir: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/DoNotDisturb/DB") }
    var hasAccess: Bool { FileManager.default.isReadableFile(atPath: dbDir.appendingPathComponent("Assertions.json").path) }

    func start() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in self?.check() }
        check()
    }

    func currentFocusName() -> String? {
        guard let a = try? Data(contentsOf: dbDir.appendingPathComponent("Assertions.json")),
              let aj = try? JSONSerialization.jsonObject(with: a) as? [String: Any],
              let records = ((aj["data"] as? [[String: Any]])?.first?["storeAssertionRecords"] as? [[String: Any]]),
              let modeID = (records.last?["assertionDetails"] as? [String: Any])?["assertionDetailsModeIdentifier"] as? String else { return nil }
        if let c = try? Data(contentsOf: dbDir.appendingPathComponent("ModeConfigurations.json")),
           let cj = try? JSONSerialization.jsonObject(with: c) as? [String: Any],
           let configs = (cj["data"] as? [[String: Any]])?.first?["modeConfigurations"] as? [String: Any],
           let mode = (configs[modeID] as? [String: Any])?["mode"] as? [String: Any],
           let name = mode["name"] as? String {
            return name
        }
        return modeID.contains("default") ? "Do Not Disturb" : modeID
    }

    private func check() {
        let s = AppState.shared
        let focus = currentFocusName()
        if s.currentFocus != focus { s.currentFocus = focus }
        guard focus != lastFocus else { return }
        lastFocus = focus
        if let focus, let p = s.profiles.first(where: { ($0.focusName ?? "").caseInsensitiveCompare(focus) == .orderedSame }) {
            profileSetByFocus = p.id
            s.activate(p.id)
        } else if focus == nil, let id = profileSetByFocus, s.activeProfileID == id {
            profileSetByFocus = nil
            s.activate(s.profiles[0].id)
        }
    }
}
