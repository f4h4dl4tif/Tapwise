import SwiftUI
import AppKit

@main
struct TapwiseApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @ObservedObject private var state = AppState.shared

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(state)
        } label: {
            Image(systemName: state.flash ? "checkmark.circle.fill" : (state.isListening ? (state.smartPauseReason == nil ? "hand.tap.fill" : "hand.tap") : "hand.tap"))
                .symbolRenderingMode(.hierarchical)
                .opacity(state.isListening ? 1 : 0.55)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    static private(set) var shared: AppDelegate!
    private var settingsWindow: NSWindow?
    private var permissionTimer: Timer?
    let navigation = SettingsNavigation()

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        NSApp.setActivationPolicy(.accessory)
        TapEngine.shared.start()
        SyncManager.shared.start()
        FocusWatcher.shared.start()
        WidgetBridge.shared.update()
        DispatchQueue.global(qos: .utility).async {
            let report = CompatibilityReport.run()
            DispatchQueue.main.async {
                AppState.shared.compatibility = report
                if report.status != .supported && ProcessInfo.processInfo.environment["TAPWISE_SNAPSHOT_DIR"] == nil && !Self.isGlassSnapshot {
                    self.showCompatibilityAlert(report)
                }
            }
        }

        // Watch for Accessibility being granted so we can finish setting up.
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
            let state = AppState.shared
            let was = state.accessibilityGranted
            state.refreshPermissions()
            if !was && state.accessibilityGranted { TapEngine.shared.installMonitors() }
            if let until = state.pausedUntil, until < Date() { state.pausedUntil = nil; WidgetBridge.shared.update() }
        }

        if let dir = ProcessInfo.processInfo.environment["TAPWISE_SNAPSHOT_DIR"] {
            snapshotAll(to: dir)
            return
        }
        #if DEBUG
        if let i = CommandLine.arguments.firstIndex(of: "--glass-snapshot"), i + 1 < CommandLine.arguments.count {
            GlassSnapshot.run(dir: CommandLine.arguments[i + 1], delegate: self)
            return
        }
        #endif

        if !AppState.shared.hasOnboarded {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.openSettings(.welcome) }
        }
    }

    /// Developer aid: writes a PNG of every settings pane and the menu-bar panel.
    private func snapshotAll(to dir: String) {
        func save(_ view: NSView, _ name: String) {
            guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
        }
        let env = ProcessInfo.processInfo.environment
        if let look = env["TAPWISE_SNAPSHOT_APPEARANCE"] {
            NSApp.appearance = NSAppearance(named: look == "light" ? .aqua : .darkAqua)
        }
        let menu = NSHostingView(rootView: MenuBarView().environmentObject(AppState.shared)
            .background(Color(nsColor: .windowBackgroundColor)))
        menu.frame = NSRect(origin: .zero, size: menu.fittingSize)
        let menuWindow = NSWindow(contentRect: menu.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        menuWindow.contentView = menu
        menuWindow.orderFrontRegardless()
        openSettings(.welcome)
        if let h = env["TAPWISE_SNAPSHOT_HEIGHT"].flatMap(Double.init) { settingsWindow?.setContentSize(NSSize(width: 860, height: h)) }
        var panes = SettingsPane.allCases
        func next() {
            guard !panes.isEmpty else {
                save(menu, "menubar")
                // Floating panels.
                HUD.shared.show(symbol: "camera.viewfinder", text: "Screenshot to clipboard", caption: "Double tap")
                ScanMenu.shared.open()
                let result = ResultPanel.show(title: "Translation · French", symbol: "translate")
                result.canReplace = true
                result.finish("Bonjour, la réunion commence à dix heures. Merci de préparer vos notes à l'avance.")
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    for w in NSApp.windows where w.isVisible && w !== self.settingsWindow && w !== menuWindow {
                        if let v = w.contentView, v.bounds.width > 10 { save(v, "panel-\(Int(v.bounds.width))") }
                    }
                    NSApp.terminate(nil)
                }
                return
            }
            let pane = panes.removeFirst()
            navigation.pane = pane
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                if let v = self.settingsWindow?.contentView { save(v, pane.rawValue) }
                next()
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { next() }
    }

    private func showCompatibilityAlert(_ report: CompatibilityReport) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = report.title
        alert.informativeText = report.message + "\n\nModel: \(report.modelName) (\(report.identifier)) · \(report.chip)"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open Tapwise Anyway")
        alert.addButton(withTitle: "Quit")
        if alert.runModal() == .alertSecondButtonReturn { NSApp.terminate(nil) }
    }

    // MARK: URL commands — tapwise://toggle, on, off, resume, pause?minutes=15,
    // profile/<name>, trigger/<gesture>, settings

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls { handle(url) }
    }

    func handle(_ url: URL) {
        guard url.scheme == "tapwise" else { return }
        let s = AppState.shared
        let command = url.host ?? ""
        let arg = url.pathComponents.dropFirst().joined(separator: "/").removingPercentEncoding ?? ""
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        switch command {
        case "toggle":
            s.toggleListening()
            HUD.shared.show(symbol: s.isListening ? "hand.tap.fill" : "hand.raised.slash.fill",
                            text: s.isListening ? "Tapwise on" : "Tapwise off", caption: "Tapwise")
        case "on", "resume": s.resume()
        case "off": s.enabled = false
        case "pause":
            let minutes = query.first { $0.name == "minutes" }?.value.flatMap(Int.init)
            s.pause(minutes: minutes)
        case "profile":
            if s.activate(named: arg) {
                HUD.shared.show(symbol: s.activeProfile.symbol, text: "\(s.activeProfile.name) profile", caption: "Tapwise")
            }
        case "trigger":
            if let g = Gesture(rawValue: arg) { TapEngine.shared.trigger(g) }
        case "settings":
            openSettings(SettingsPane(rawValue: arg))
        default: break
        }
        WidgetBridge.shared.update()
    }

    #if DEBUG
    var settingsWindowForSnapshot: NSWindow? { settingsWindow }
    static var isGlassSnapshot: Bool { CommandLine.arguments.contains("--glass-snapshot") }
    #else
    static var isGlassSnapshot: Bool { false }
    #endif

    func openSettings(_ pane: SettingsPane? = nil) {
        if let pane { navigation.pane = pane }
        if settingsWindow == nil {
            let hosting = NSHostingController(rootView: SettingsView()
                .environmentObject(AppState.shared)
                .environmentObject(navigation))
            let w = NSWindow(contentViewController: hosting)
            w.title = "Tapwise"
            w.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true
            w.toolbarStyle = .unified
            w.setContentSize(NSSize(width: 860, height: 620))
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}

enum SettingsPane: String, CaseIterable, Identifiable {
    case welcome, gestures, profiles, calibration, general, accessibility, stats, sync, permissions, about
    var id: String { rawValue }
    static let sections: [(String, [SettingsPane])] = [
        ("Setup", [.welcome, .calibration, .permissions]),
        ("Customize", [.gestures, .profiles, .general, .accessibility]),
        ("More", [.stats, .sync, .about]),
    ]
    var title: String {
        switch self {
        case .welcome: return "Get Started"
        case .gestures: return "Gestures"
        case .profiles: return "Profiles"
        case .calibration: return "Calibration"
        case .accessibility: return "Accessibility"
        case .stats: return "Stats"
        case .sync: return "Sync & Backup"
        case .general: return "General"
        case .permissions: return "Permissions"
        case .about: return "About"
        }
    }
    var symbol: String {
        switch self {
        case .welcome: return "sparkles"
        case .gestures: return "hand.tap.fill"
        case .profiles: return "person.2.crop.square.stack.fill"
        case .calibration: return "waveform.path.ecg"
        case .accessibility: return "accessibility"
        case .stats: return "chart.bar.fill"
        case .sync: return "icloud.fill"
        case .general: return "gearshape.fill"
        case .permissions: return "lock.shield.fill"
        case .about: return "info.circle.fill"
        }
    }
    var tint: Color {
        switch self {
        case .welcome: return .orange
        case .gestures: return .blue
        case .profiles: return .purple
        case .calibration: return .pink
        case .accessibility: return .blue
        case .stats: return .orange
        case .sync: return .cyan
        case .general: return .gray
        case .permissions: return .green
        case .about: return .indigo
        }
    }
}

final class SettingsNavigation: ObservableObject {
    @Published var pane: SettingsPane = SettingsPane(rawValue: UserDefaults.standard.string(forKey: "lastPane") ?? "") ?? .gestures {
        didSet { UserDefaults.standard.set(pane.rawValue, forKey: "lastPane") }
    }
}

func openPrivacySettings(_ anchor: String) {
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") {
        NSWorkspace.shared.open(url)
    }
}

func openAccessibilitySettings() {
    let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
    _ = AXIsProcessTrustedWithOptions(options)
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
        NSWorkspace.shared.open(url)
    }
}
