import Foundation

enum ActionCategory: String, CaseIterable, Identifiable, Codable {
    case screenshots = "Screenshots & clipboard"
    case media = "Media & volume"
    case display = "Display & focus"
    case custom = "Custom shortcuts"
    case windows = "Windows & workspace"
    case lock = "Lock & sleep"
    case connectivity = "Connectivity"
    case system = "System & utilities"
    case presenter = "Presenter"
    case ai = "Apple Intelligence"
    case developer = "Developer"
    case home = "Smart home"
    case accessibility = "Accessibility"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .screenshots: return "camera.viewfinder"
        case .media: return "speaker.wave.2.fill"
        case .display: return "sun.max.fill"
        case .custom: return "command"
        case .windows: return "macwindow.on.rectangle"
        case .lock: return "lock.fill"
        case .connectivity: return "wifi"
        case .system: return "gearshape.fill"
        case .presenter: return "play.rectangle.fill"
        case .ai: return "apple.intelligence"
        case .developer: return "terminal.fill"
        case .home: return "house.fill"
        case .accessibility: return "accessibility"
        }
    }
}

enum ActionKind: String, CaseIterable, Codable, Identifiable {
    case none
    // Screenshots & clipboard
    case screenshotClipboard, screenshotDesktop, screenshotArea, copy, paste, pasteMatchStyle, undo, redo
    // Media & volume
    case toggleMute, volumeUp, volumeDown, playPause, nextTrack, previousTrack
    // Display & focus
    case toggleMicrophone, brightnessUp, brightnessDown, keyboardLightUp, keyboardLightDown, toggleFocus
    // Custom shortcuts
    case keyboardShortcut, openApp, openURL, runShortcut
    // Windows & workspace
    case missionControl, spotlight, quickNote, minimizeWindow, closeWindow, windowLeftHalf, windowRightHalf
    case maximizeWindow, toggleFullScreen, hideApp, hideOthers, previousSpace, nextSpace, previousApp, appSwitcher, quitApp
    // Lock & sleep
    case lockScreen, screenSaver, sleepDisplay
    // Connectivity
    case toggleWiFi, toggleBluetooth, ejectDisks
    // System & utilities
    case emptyTrash, batteryStatus, newEmail, weather
    // Chains
    case chain
    // Presenter
    case nextSlide, previousSlide, blackoutSlide
    // Apple Intelligence
    case summarizeScreen, translateSelection, proofreadSelection, startDictation
    // Developer
    case runScript, webhook, raycast, alfred
    // Smart home
    case homeScene, openHome
    // Accessibility
    case scanMenu, readSelection, sayTime

    var id: String { rawValue }

    static var library: [ActionKind] { allCases.filter { $0 != .none } }

    var title: String {
        switch self {
        case .none: return "Do nothing"
        case .screenshotClipboard: return "Screenshot to clipboard"
        case .screenshotDesktop: return "Screenshot to desktop"
        case .screenshotArea: return "Capture selected area"
        case .copy: return "Copy"
        case .paste: return "Paste"
        case .pasteMatchStyle: return "Paste without formatting"
        case .undo: return "Undo"
        case .redo: return "Redo"
        case .toggleMute: return "Mute or unmute sound"
        case .volumeUp: return "Volume up"
        case .volumeDown: return "Volume down"
        case .playPause: return "Play or pause"
        case .nextTrack: return "Next track"
        case .previousTrack: return "Previous track"
        case .toggleMicrophone: return "Mute or unmute microphone"
        case .brightnessUp: return "Brightness up"
        case .brightnessDown: return "Brightness down"
        case .keyboardLightUp: return "Keyboard backlight up"
        case .keyboardLightDown: return "Keyboard backlight down"
        case .toggleFocus: return "Toggle Focus"
        case .keyboardShortcut: return "Press a keyboard shortcut"
        case .openApp: return "Open an application"
        case .openURL: return "Open a URL"
        case .runShortcut: return "Run an Apple Shortcut"
        case .missionControl: return "Mission Control"
        case .spotlight: return "Spotlight search"
        case .quickNote: return "Quick Note"
        case .minimizeWindow: return "Minimize front window"
        case .closeWindow: return "Close front window"
        case .windowLeftHalf: return "Window to left half"
        case .windowRightHalf: return "Window to right half"
        case .maximizeWindow: return "Maximize window"
        case .toggleFullScreen: return "Toggle full screen"
        case .hideApp: return "Hide front app"
        case .hideOthers: return "Hide other apps"
        case .previousSpace: return "Previous Space"
        case .nextSpace: return "Next Space"
        case .previousApp: return "Switch to previous app"
        case .appSwitcher: return "Step through app switcher"
        case .quitApp: return "Quit front app"
        case .lockScreen: return "Lock screen"
        case .screenSaver: return "Start screen saver"
        case .sleepDisplay: return "Sleep display"
        case .toggleWiFi: return "Toggle Wi-Fi"
        case .toggleBluetooth: return "Toggle Bluetooth"
        case .ejectDisks: return "Eject external disks"
        case .emptyTrash: return "Empty Trash"
        case .batteryStatus: return "Battery status"
        case .newEmail: return "New email"
        case .weather: return "Current weather"
        case .chain: return "Run a chain of actions"
        case .nextSlide: return "Next slide"
        case .previousSlide: return "Previous slide"
        case .blackoutSlide: return "Black out the screen"
        case .summarizeScreen: return "Summarize what's on screen"
        case .translateSelection: return "Translate selected text"
        case .proofreadSelection: return "Proofread selected text"
        case .startDictation: return "Start dictation"
        case .runScript: return "Run a shell script"
        case .webhook: return "Call a webhook"
        case .raycast: return "Trigger Raycast"
        case .alfred: return "Trigger an Alfred workflow"
        case .homeScene: return "Run a Home scene"
        case .openHome: return "Open Home"
        case .scanMenu: return "Show one-hand action menu"
        case .readSelection: return "Read selected text aloud"
        case .sayTime: return "Say the time"
        }
    }

    var symbol: String {
        switch self {
        case .none: return "circle.slash"
        case .screenshotClipboard: return "camera.viewfinder"
        case .screenshotDesktop: return "camera.on.rectangle"
        case .screenshotArea: return "rectangle.dashed"
        case .copy: return "doc.on.doc"
        case .paste: return "doc.on.clipboard"
        case .pasteMatchStyle: return "textformat"
        case .undo: return "arrow.uturn.backward"
        case .redo: return "arrow.uturn.forward"
        case .toggleMute: return "speaker.slash.fill"
        case .volumeUp: return "speaker.wave.3.fill"
        case .volumeDown: return "speaker.wave.1.fill"
        case .playPause: return "playpause.fill"
        case .nextTrack: return "forward.fill"
        case .previousTrack: return "backward.fill"
        case .toggleMicrophone: return "mic.slash.fill"
        case .brightnessUp: return "sun.max.fill"
        case .brightnessDown: return "sun.min.fill"
        case .keyboardLightUp: return "light.max"
        case .keyboardLightDown: return "light.min"
        case .toggleFocus: return "moon.fill"
        case .keyboardShortcut: return "keyboard"
        case .openApp: return "app.badge"
        case .openURL: return "link"
        case .runShortcut: return "square.stack.3d.up.fill"
        case .missionControl: return "rectangle.3.group"
        case .spotlight: return "magnifyingglass"
        case .quickNote: return "note.text"
        case .minimizeWindow: return "minus.rectangle"
        case .closeWindow: return "xmark.rectangle"
        case .windowLeftHalf: return "rectangle.lefthalf.filled"
        case .windowRightHalf: return "rectangle.righthalf.filled"
        case .maximizeWindow: return "rectangle.inset.filled"
        case .toggleFullScreen: return "arrow.up.left.and.arrow.down.right"
        case .hideApp: return "eye.slash"
        case .hideOthers: return "rectangle.stack.badge.minus"
        case .previousSpace: return "chevron.left.square"
        case .nextSpace: return "chevron.right.square"
        case .previousApp: return "arrow.left.arrow.right"
        case .appSwitcher: return "square.grid.3x1.below.line.grid.1x2"
        case .quitApp: return "power"
        case .lockScreen: return "lock.fill"
        case .screenSaver: return "sparkles.tv"
        case .sleepDisplay: return "display"
        case .toggleWiFi: return "wifi"
        case .toggleBluetooth: return "dot.radiowaves.left.and.right"
        case .ejectDisks: return "eject.fill"
        case .emptyTrash: return "trash.fill"
        case .batteryStatus: return "battery.75percent"
        case .newEmail: return "envelope.fill"
        case .weather: return "cloud.sun.fill"
        case .chain: return "link.badge.plus"
        case .nextSlide: return "forward.end.fill"
        case .previousSlide: return "backward.end.fill"
        case .blackoutSlide: return "rectangle.fill"
        case .summarizeScreen: return "text.viewfinder"
        case .translateSelection: return "translate"
        case .proofreadSelection: return "text.badge.checkmark"
        case .startDictation: return "mic.badge.plus"
        case .runScript: return "terminal.fill"
        case .webhook: return "network"
        case .raycast: return "bolt.horizontal.fill"
        case .alfred: return "wand.and.stars"
        case .homeScene: return "lightbulb.fill"
        case .openHome: return "house.fill"
        case .scanMenu: return "list.bullet.rectangle.portrait.fill"
        case .readSelection: return "speaker.wave.2.bubble.fill"
        case .sayTime: return "clock.fill"
        }
    }

    var category: ActionCategory {
        switch self {
        case .none, .screenshotClipboard, .screenshotDesktop, .screenshotArea, .copy, .paste, .pasteMatchStyle, .undo, .redo: return .screenshots
        case .toggleMute, .volumeUp, .volumeDown, .playPause, .nextTrack, .previousTrack: return .media
        case .toggleMicrophone, .brightnessUp, .brightnessDown, .keyboardLightUp, .keyboardLightDown, .toggleFocus: return .display
        case .keyboardShortcut, .openApp, .openURL, .runShortcut: return .custom
        case .missionControl, .spotlight, .quickNote, .minimizeWindow, .closeWindow, .windowLeftHalf, .windowRightHalf,
             .maximizeWindow, .toggleFullScreen, .hideApp, .hideOthers, .previousSpace, .nextSpace, .previousApp, .appSwitcher, .quitApp: return .windows
        case .lockScreen, .screenSaver, .sleepDisplay: return .lock
        case .toggleWiFi, .toggleBluetooth, .ejectDisks: return .connectivity
        case .emptyTrash, .batteryStatus, .newEmail, .weather: return .system
        case .chain: return .custom
        case .nextSlide, .previousSlide, .blackoutSlide: return .presenter
        case .summarizeScreen, .translateSelection, .proofreadSelection, .startDictation: return .ai
        case .runScript, .webhook, .raycast, .alfred: return .developer
        case .homeScene, .openHome: return .home
        case .scanMenu, .readSelection, .sayTime: return .accessibility
        }
    }

    var summary: String {
        switch self {
        case .none: return "The gesture is switched off."
        case .screenshotClipboard: return "Captures the whole screen, ready to paste."
        case .screenshotDesktop: return "Saves a screenshot to your usual screenshot folder."
        case .screenshotArea: return "Drag to choose exactly what to capture."
        case .copy, .paste, .undo, .redo: return "Works in the app you're using."
        case .pasteMatchStyle: return "Pastes text using the style around it."
        case .toggleMute, .volumeUp, .volumeDown: return "Controls your Mac's output volume."
        case .playPause, .nextTrack, .previousTrack: return "Controls Music, Spotify, and most players."
        case .toggleMicrophone: return "Silences your microphone input for calls."
        case .brightnessUp, .brightnessDown: return "Adjusts the built-in display."
        case .keyboardLightUp, .keyboardLightDown: return "Adjusts the keyboard backlight."
        case .toggleFocus: return "Runs the Shortcut you choose to switch Focus on or off."
        case .keyboardShortcut: return "Sends any key combination you record."
        case .openApp: return "Opens or brings forward an app you pick."
        case .openURL: return "Opens a web page or app link."
        case .runShortcut: return "Runs one of your Shortcuts."
        case .windowLeftHalf, .windowRightHalf, .maximizeWindow: return "Arranges the front window on its screen."
        case .appSwitcher: return "Keep tapping to step through open apps."
        case .quitApp: return "Quits the app in front (Finder stays open)."
        case .emptyTrash: return "Permanently deletes the items in the Trash."
        case .batteryStatus: return "Shows the charge level and time remaining."
        case .weather: return "Shows the current conditions where you are."
        case .newEmail: return "Starts a new message in your mail app."
        case .chain: return "Runs several actions in a row, with pauses between them."
        case .nextSlide, .previousSlide: return "Works in Keynote, PowerPoint, and Google Slides."
        case .blackoutSlide: return "Blacks out the slide; tap again to bring it back."
        case .summarizeScreen: return "Apple Intelligence reads the screen and sums it up."
        case .translateSelection: return "Translates the selected text with Apple Intelligence."
        case .proofreadSelection: return "Fixes spelling and grammar in the selected text."
        case .startDictation: return "Set Dictation's shortcut to “Press Control Key Twice”."
        case .runScript: return "Runs a zsh script on your Mac."
        case .webhook: return "Sends a request to a URL, e.g. IFTTT, Zapier, or Home Assistant."
        case .raycast: return "Opens a Raycast deeplink, such as a command or script."
        case .alfred: return "Runs an External Trigger in an Alfred workflow."
        case .homeScene: return "Runs a Shortcut that controls your HomeKit scene or accessory."
        case .openHome: return "Opens the Home app."
        case .scanMenu: return "Shows a menu that steps through actions; tap to choose."
        case .readSelection: return "Speaks the selected text."
        case .sayTime: return "Speaks the current time."
        default: return "One tap away."
        }
    }

    /// Whether the action needs the user to fill something in.
    var needsParameter: Bool {
        [.keyboardShortcut, .openApp, .openURL, .runShortcut, .toggleFocus, .chain, .runScript, .webhook,
         .raycast, .alfred, .homeScene, .translateSelection].contains(self)
    }

    /// Rough seconds saved compared with doing it by hand, used by Stats.
    var secondsSaved: Double {
        switch category {
        case .screenshots: return [.copy, .paste, .undo, .redo].contains(self) ? 1 : 3
        case .media: return 2
        case .display: return 3
        case .custom: return self == .chain ? 10 : 4
        case .windows: return 3
        case .lock: return 3
        case .connectivity: return 5
        case .system: return 5
        case .presenter: return 1
        case .ai: return 20
        case .developer: return 8
        case .home: return 8
        case .accessibility: return 4
        }
    }
}

struct KeyCombo: Codable, Equatable {
    var keyCode: UInt16
    var modifiers: UInt   // NSEvent.ModifierFlags raw value (device-independent part)
    var display: String
}

struct ChainStep: Codable, Equatable, Identifiable {
    var id = UUID()
    var config: ActionConfig
    /// Pause before this step runs, in seconds.
    var delay: Double = 0.3
}

struct ActionConfig: Codable, Equatable {
    var kind: ActionKind = .none
    var keyCombo: KeyCombo?
    var appPath: String?
    var url: String?
    var shortcutName: String?
    var steps: [ChainStep]?
    var script: String?
    var method: String?
    var body: String?
    var alfredWorkflow: String?
    var alfredTrigger: String?
    var language: String?

    var displayTitle: String {
        switch kind {
        case .keyboardShortcut: return keyCombo.map { "Press \($0.display)" } ?? kind.title
        case .openApp:
            if let p = appPath { return "Open \(URL(fileURLWithPath: p).deletingPathExtension().lastPathComponent)" }
            return kind.title
        case .openURL: return url.flatMap { URL(string: $0)?.host }.map { "Open \($0)" } ?? kind.title
        case .runShortcut, .homeScene: return shortcutName.map { "Run “\($0)”" } ?? kind.title
        case .chain:
            let n = steps?.count ?? 0
            return n == 0 ? kind.title : "Chain of \(n) action\(n == 1 ? "" : "s")"
        case .webhook: return url.flatMap { URL(string: $0)?.host }.map { "Call \($0)" } ?? kind.title
        case .alfred: return alfredTrigger.map { "Alfred “\($0)”" } ?? kind.title
        case .translateSelection: return "Translate to \(language ?? "English")"
        default: return kind.title
        }
    }

    var isIncomplete: Bool {
        switch kind {
        case .keyboardShortcut: return keyCombo == nil
        case .openApp: return appPath == nil
        case .openURL: return (url ?? "").isEmpty
        case .runShortcut, .homeScene: return (shortcutName ?? "").isEmpty
        case .chain: return (steps ?? []).isEmpty
        case .runScript: return (script ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .webhook, .raycast: return (url ?? "").isEmpty
        case .alfred: return (alfredWorkflow ?? "").isEmpty || (alfredTrigger ?? "").isEmpty
        default: return false
        }
    }
}

enum Gesture: String, CaseIterable, Codable, Identifiable {
    case singleTap, doubleTap, tripleTap, leftDoubleTap, rightDoubleTap, tapAndHold, knock
    var id: String { rawValue }

    var title: String {
        switch self {
        case .singleTap: return "Single tap"
        case .doubleTap: return "Double tap"
        case .tripleTap: return "Triple tap"
        case .leftDoubleTap: return "Double tap · left side"
        case .rightDoubleTap: return "Double tap · right side"
        case .tapAndHold: return "Tap and hold"
        case .knock: return "Knock pattern"
        }
    }

    var shortTitle: String {
        switch self {
        case .leftDoubleTap: return "Left double tap"
        case .rightDoubleTap: return "Right double tap"
        default: return title
        }
    }

    var symbol: String {
        switch self {
        case .singleTap: return "hand.point.up.left.fill"
        case .doubleTap: return "hand.tap.fill"
        case .tripleTap: return "hand.point.up.braille.fill"
        case .leftDoubleTap: return "hand.point.left.fill"
        case .rightDoubleTap: return "hand.point.right.fill"
        case .tapAndHold: return "hand.raised.fill"
        case .knock: return "metronome.fill"
        }
    }

    var summary: String {
        switch self {
        case .singleTap: return "One deliberate tap. Slightly slower, since Tapwise waits to see if more taps follow."
        case .doubleTap: return "Two quick taps on the palm rest. The everyday gesture."
        case .tripleTap: return "Three quick taps."
        case .leftDoubleTap: return "A double tap on the left of the palm rest. Teach it in Calibration."
        case .rightDoubleTap: return "A double tap on the right of the palm rest. Teach it in Calibration."
        case .tapAndHold: return "Tap firmly, then keep pressing for a moment. Works best on a soft surface or your lap."
        case .knock: return "Your own rhythm of 3 to 6 taps, like a secret knock."
        }
    }

    var isExperimental: Bool { [.leftDoubleTap, .rightDoubleTap, .tapAndHold].contains(self) }
}

struct KnockPattern: Codable, Equatable {
    /// Gaps between taps in seconds.
    var intervals: [Double]
    var tapCount: Int { intervals.count + 1 }
    var total: Double { intervals.reduce(0, +) }

    func matches(_ times: [TimeInterval]) -> Bool {
        guard times.count == tapCount, times.count >= 2 else { return false }
        let gaps = zip(times.dropFirst(), times).map { $0 - $1 }
        let t = gaps.reduce(0, +)
        guard t > 0, total > 0, abs(t - total) / total < 0.45 else { return false }
        for (g, r) in zip(gaps, intervals) where abs(g / t - r / total) > 0.12 { return false }
        return true
    }
}

struct AppRule: Codable, Equatable, Identifiable {
    var id = UUID()
    var bundleID: String
    var appName: String
    var appPath: String
    var actions: [String: ActionConfig] = [:]
}

struct ProfileSchedule: Codable, Equatable {
    var enabled = false
    var days: Set<Int> = [2, 3, 4, 5, 6]    // Calendar weekday: 1 = Sunday
    var start = 9 * 60                      // minutes after midnight
    var end = 17 * 60

    func contains(_ date: Date) -> Bool {
        guard enabled else { return false }
        let cal = Calendar.current
        let c = cal.dateComponents([.weekday, .hour, .minute], from: date)
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let day = c.weekday ?? 1
        if start <= end { return days.contains(day) && m >= start && m < end }
        // Overnight: e.g. 22:00–06:00 belongs to the day it started.
        let prev = day == 1 ? 7 : day - 1
        return (days.contains(day) && m >= start) || (days.contains(prev) && m < end)
    }
}

struct Profile: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    var symbol: String
    var actions: [String: ActionConfig] = [:]
    var appRules: [AppRule] = []
    var schedule = ProfileSchedule()
    /// Name of a Focus that switches to this profile (needs Full Disk Access or a Shortcuts automation).
    var focusName: String?

    func action(for g: Gesture) -> ActionConfig { actions[g.rawValue] ?? ActionConfig() }

    static func defaults() -> [Profile] {
        func a(_ pairs: [(Gesture, ActionKind)]) -> [String: ActionConfig] {
            Dictionary(uniqueKeysWithValues: pairs.map { ($0.0.rawValue, ActionConfig(kind: $0.1)) })
        }
        return [
            Profile(name: "Everyday", symbol: "hand.tap.fill", actions: a([(.doubleTap, .screenshotClipboard)])),
            Profile(name: "Work", symbol: "briefcase.fill", actions: a([(.doubleTap, .toggleMicrophone), (.tripleTap, .lockScreen)])),
            Profile(name: "Gaming", symbol: "gamecontroller.fill", actions: a([(.doubleTap, .screenshotDesktop), (.tripleTap, .toggleMute)])),
            Profile(name: "Presenting", symbol: "play.rectangle.fill", actions: a([(.doubleTap, .nextSlide), (.tripleTap, .previousSlide)])),
        ]
    }
}
