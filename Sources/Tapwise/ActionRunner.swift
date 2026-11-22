import AppKit
import Carbon.HIToolbox

/// Performs an action and reports what to show in the confirmation HUD.
enum ActionRunner {
    struct Feedback { var symbol: String; var text: String }

    static func perform(_ config: ActionConfig, completion: @escaping (Feedback?) -> Void) {
        let weatherCity = AppState.shared.weatherCity
        let kind = config.kind
        let ok = Feedback(symbol: kind.symbol, text: config.displayTitle)
        switch kind {
        case .none: completion(nil); return

        // Screenshots & clipboard — use the system shortcuts so macOS handles saving and sounds.
        case .screenshotClipboard: KeySender.press(kVK_ANSI_3, [.maskCommand, .maskShift, .maskControl])
        case .screenshotDesktop: KeySender.press(kVK_ANSI_3, [.maskCommand, .maskShift])
        case .screenshotArea: KeySender.press(kVK_ANSI_4, [.maskCommand, .maskShift])
        case .copy: KeySender.press(kVK_ANSI_C, .maskCommand)
        case .paste: KeySender.press(kVK_ANSI_V, .maskCommand)
        case .pasteMatchStyle: KeySender.press(kVK_ANSI_V, [.maskCommand, .maskShift, .maskAlternate])
        case .undo: KeySender.press(kVK_ANSI_Z, .maskCommand)
        case .redo: KeySender.press(kVK_ANSI_Z, [.maskCommand, .maskShift])

        // Media keys show the native on-screen indicator, so no extra HUD.
        case .toggleMute: KeySender.media(.mute); completion(nil); return
        case .volumeUp: KeySender.media(.soundUp); completion(nil); return
        case .volumeDown: KeySender.media(.soundDown); completion(nil); return
        case .playPause: KeySender.media(.play)
        case .nextTrack: KeySender.media(.next)
        case .previousTrack: KeySender.media(.previous)

        case .toggleMicrophone:
            let muted = SystemHelpers.toggleMicrophone()
            completion(Feedback(symbol: muted ? "mic.slash.fill" : "mic.fill", text: muted ? "Microphone muted" : "Microphone on")); return
        case .brightnessUp: KeySender.media(.brightnessUp); completion(nil); return
        case .brightnessDown: KeySender.media(.brightnessDown); completion(nil); return
        case .keyboardLightUp: KeySender.media(.illuminationUp); completion(nil); return
        case .keyboardLightDown: KeySender.media(.illuminationDown); completion(nil); return
        case .toggleFocus:
            let name = (config.shortcutName ?? "").isEmpty ? "Toggle Focus" : config.shortcutName!
            if SystemHelpers.shortcutNames().contains(name) {
                SystemHelpers.runShortcut(name)
            } else {
                completion(Feedback(symbol: "exclamationmark.triangle.fill", text: "Create a Shortcut named “\(name)”")); return
            }

        // Custom
        case .keyboardShortcut:
            guard let combo = config.keyCombo else { completion(incomplete); return }
            KeySender.press(combo)
        case .openApp:
            guard let path = config.appPath else { completion(incomplete); return }
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: .init())
        case .openURL:
            guard let s = config.url, let url = URL(string: s.contains("://") ? s : "https://\(s)") else { completion(incomplete); return }
            NSWorkspace.shared.open(url)
        case .runShortcut:
            guard let name = config.shortcutName, !name.isEmpty else { completion(incomplete); return }
            SystemHelpers.runShortcut(name)

        // Windows & workspace
        case .missionControl: openSystemApp("/System/Applications/Mission Control.app")
        case .spotlight: KeySender.press(kVK_Space, .maskCommand); completion(nil); return
        case .quickNote: KeySender.press(kVK_ANSI_Q, .maskSecondaryFn)
        case .minimizeWindow: KeySender.press(kVK_ANSI_M, .maskCommand)
        case .closeWindow: KeySender.press(kVK_ANSI_W, .maskCommand)
        case .windowLeftHalf: if !WindowManager.place(.leftHalf) { completion(noWindow); return }
        case .windowRightHalf: if !WindowManager.place(.rightHalf) { completion(noWindow); return }
        case .maximizeWindow: if !WindowManager.place(.maximize) { completion(noWindow); return }
        case .toggleFullScreen: if !WindowManager.toggleFullScreen() { KeySender.press(kVK_ANSI_F, [.maskCommand, .maskControl]) }
        case .hideApp: KeySender.press(kVK_ANSI_H, .maskCommand)
        case .hideOthers: KeySender.press(kVK_ANSI_H, [.maskCommand, .maskAlternate])
        case .previousSpace: KeySender.press(kVK_LeftArrow, [.maskControl, .maskSecondaryFn, .maskNumericPad])
        case .nextSpace: KeySender.press(kVK_RightArrow, [.maskControl, .maskSecondaryFn, .maskNumericPad])
        case .previousApp: KeySender.switchToPreviousApp(); completion(nil); return
        case .appSwitcher: KeySender.stepAppSwitcher(); completion(nil); return
        case .quitApp:
            guard let app = NSWorkspace.shared.frontmostApplication,
                  app.bundleIdentifier != "com.apple.finder",
                  app.bundleIdentifier != Bundle.main.bundleIdentifier else {
                completion(Feedback(symbol: "power", text: "Nothing to quit")); return
            }
            let name = app.localizedName ?? "app"
            app.terminate()
            completion(Feedback(symbol: "power", text: "Quit \(name)")); return

        // Lock & sleep
        case .lockScreen: KeySender.press(kVK_ANSI_Q, [.maskCommand, .maskControl]); completion(nil); return
        case .screenSaver: openSystemApp("/System/Library/CoreServices/ScreenSaverEngine.app"); completion(nil); return
        case .sleepDisplay: SystemHelpers.run("/usr/bin/pmset", ["displaysleepnow"]); completion(nil); return

        // Connectivity
        case .toggleWiFi:
            guard let on = SystemHelpers.toggleWiFi() else { completion(Feedback(symbol: "wifi.exclamationmark", text: "Wi-Fi unavailable")); return }
            completion(Feedback(symbol: on ? "wifi" : "wifi.slash", text: on ? "Wi-Fi on" : "Wi-Fi off")); return
        case .toggleBluetooth:
            guard let on = SystemHelpers.toggleBluetooth() else { completion(Feedback(symbol: "exclamationmark.triangle.fill", text: "Bluetooth unavailable")); return }
            completion(Feedback(symbol: "dot.radiowaves.left.and.right", text: on ? "Bluetooth on" : "Bluetooth off")); return
        case .ejectDisks:
            let n = SystemHelpers.ejectExternalDisks()
            completion(Feedback(symbol: "eject.fill", text: n == 0 ? "No disks to eject" : n == 1 ? "Ejected 1 disk" : "Ejected \(n) disks")); return

        // System & utilities
        case .emptyTrash:
            DispatchQueue.global().async {
                SystemHelpers.appleScript("tell application \"Finder\" to empty trash")
                DispatchQueue.main.async { completion(Feedback(symbol: "trash.fill", text: "Trash emptied")) }
            }
            return
        case .batteryStatus:
            let b = SystemHelpers.batteryDescription()
            completion(Feedback(symbol: b.symbol, text: b.text)); return
        case .newEmail: NSWorkspace.shared.open(URL(string: "mailto:")!)
        case .weather:
            completion(Feedback(symbol: "cloud.sun.fill", text: "Checking the weather…"))
            SystemHelpers.fetchWeather(city: weatherCity) { text in
                completion(Feedback(symbol: "cloud.sun.fill", text: text ?? "Weather unavailable"))
            }
            return

        // Chains
        case .chain:
            runChain(config.steps ?? [], index: 0, completion: completion)
            return

        // Presenter — arrow keys and B work in Keynote, PowerPoint, and Google Slides.
        case .nextSlide: KeySender.press(kVK_RightArrow, [.maskSecondaryFn, .maskNumericPad]); completion(nil); return
        case .previousSlide: KeySender.press(kVK_LeftArrow, [.maskSecondaryFn, .maskNumericPad]); completion(nil); return
        case .blackoutSlide: KeySender.press(kVK_ANSI_B); completion(nil); return

        // Apple Intelligence
        case .summarizeScreen: AIActions.summarizeScreen(); completion(nil); return
        case .translateSelection: AIActions.translateSelection(to: config.language ?? "English"); completion(nil); return
        case .proofreadSelection: AIActions.proofreadSelection(); completion(nil); return
        case .startDictation: KeySender.doublePressControl()

        // Developer
        case .runScript:
            guard let script = config.script, !script.isEmpty else { completion(incomplete); return }
            DeveloperActions.runScript(script, completion: completion); return
        case .webhook:
            guard let url = config.url, !url.isEmpty else { completion(incomplete); return }
            DeveloperActions.callWebhook(url: url, method: config.method ?? "POST", body: config.body, completion: completion); return
        case .raycast:
            guard let s = config.url, let url = URL(string: s.contains("://") ? s : "raycast://\(s)") else { completion(incomplete); return }
            NSWorkspace.shared.open(url)
        case .alfred:
            guard let wf = config.alfredWorkflow, let trigger = config.alfredTrigger, !wf.isEmpty, !trigger.isEmpty else { completion(incomplete); return }
            DeveloperActions.runAlfred(workflow: wf, trigger: trigger, completion: completion); return

        // Smart home (HomeKit scenes run through a Shortcut)
        case .homeScene:
            guard let name = config.shortcutName, !name.isEmpty else { completion(incomplete); return }
            SystemHelpers.runShortcut(name)
        case .openHome: openSystemApp("/System/Applications/Home.app")

        // Accessibility
        case .scanMenu: ScanMenu.shared.open(); completion(nil); return
        case .readSelection:
            Selection.read { text in
                guard let text, !text.isEmpty else { completion(Feedback(symbol: "text.cursor", text: "Select some text first")); return }
                Speech.say(text)
                completion(ok)
            }
            return
        case .sayTime:
            let t = Date().formatted(date: .omitted, time: .shortened)
            Speech.say("It's \(t)")
            completion(Feedback(symbol: "clock.fill", text: t)); return
        }
        completion(ok)
    }

    /// Runs chain steps one after another, waiting `delay` before each.
    private static func runChain(_ steps: [ChainStep], index: Int, completion: @escaping (Feedback?) -> Void) {
        guard index < steps.count else {
            completion(Feedback(symbol: "link", text: "Ran \(steps.count) action\(steps.count == 1 ? "" : "s")"))
            return
        }
        let step = steps[index]
        DispatchQueue.main.asyncAfter(deadline: .now() + (index == 0 ? 0 : step.delay)) {
            if step.config.kind != .chain {
                perform(step.config) { _ in }
            }
            runChain(steps, index: index + 1, completion: completion)
        }
    }

    private static let incomplete = Feedback(symbol: "exclamationmark.triangle.fill", text: "Finish setting up this action")
    private static let noWindow = Feedback(symbol: "macwindow", text: "No window to arrange")

    private static func openSystemApp(_ path: String) {
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: .init())
    }
}
