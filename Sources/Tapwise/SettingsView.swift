import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var nav: SettingsNavigation

    var body: some View {
        NavigationSplitView {
            List(selection: Binding(get: { nav.pane }, set: { if let p = $0 { nav.pane = p } })) {
                ForEach(SettingsPane.sections, id: \.0) { section in
                    Section(section.0) {
                        ForEach(section.1) { pane in
                            Label {
                                Text(pane.title).font(.system(size: 13, weight: .medium))
                            } icon: {
                                SymbolTile(symbol: pane.symbol, color: pane.tint, size: 22)
                            }
                            .tag(pane)
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(210)
        } detail: {
            ScrollView {
                Group {
                    switch nav.pane {
                    case .welcome: WelcomePane()
                    case .gestures: GesturesPane()
                    case .profiles: ProfilesPane()
                    case .calibration: CalibrationPane()
                    case .accessibility: AccessibilityPane()
                    case .stats: StatsPane()
                    case .sync: SyncPane()
                    case .general: GeneralPane()
                    case .permissions: PermissionsPane()
                    case .about: AboutPane()
                    }
                }
                .id(nav.pane)
                .transition(.opacity)
                .padding(.horizontal, 36).padding(.top, 24).padding(.bottom, 36)
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(Color(nsColor: .windowBackgroundColor))
            .animation(.easeOut(duration: 0.18), value: nav.pane)
        }
        .frame(minWidth: 820, minHeight: 580)
    }
}

// MARK: - Get Started

struct WelcomePane: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var nav: SettingsNavigation

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .center, spacing: 24) {
            VStack(alignment: .leading, spacing: 0) {
                Text("A new gesture for your MacBook").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.accentColor).padding(.bottom, 8)
                Text("A little tap.").font(.system(size: 44, weight: .bold)).tracking(-1.2)
                Text("A lot less effort.").font(.system(size: 44, weight: .bold)).tracking(-1.2).foregroundStyle(.secondary)
                Text("Double-tap the body of your MacBook to run the shortcut you use most.")
                    .font(.system(size: 16)).foregroundStyle(.secondary).padding(.top, 8)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            MacBookTapIllustration().frame(width: 250)
            }
            if let c = state.compatibility { CompatibilityCard(report: c) }
            VStack(spacing: 12) {
                step(1, "Make it yours.", "Pick a profile and choose what each gesture does.", done: !state.assignedGestures.isEmpty, action: ("Choose actions", { nav.pane = .gestures }))
                step(2, "Allow Accessibility.", "Lets Tapwise press keys and arrange windows for you.", done: state.accessibilityGranted, action: ("Open Settings", { openAccessibilitySettings() }))
                step(3, "Find your touch.", "A quick calibration learns how firmly you tap, so typing never sets it off.", done: state.hasCalibrated, action: ("Calibrate", { nav.pane = .calibration }))
            }
            HStack {
                Spacer()
                Button("Done") { state.hasOnboarded = true; nav.pane = .gestures }.buttonStyle(PillButtonStyle())
            }
        }
    }

    private func step(_ n: Int, _ title: String, _ text: String, done: Bool, action: (String, () -> Void)) -> some View {
        Card {
            HStack(spacing: 14) {
                Text(String(format: "%02d", n)).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(Color.accentColor)
                    .frame(width: 30, height: 30).background(Circle().fill(Color.accentColor.opacity(0.12)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 15, weight: .semibold))
                    Text(text).font(.system(size: 13)).foregroundStyle(.secondary)
                }
                Spacer()
                if done {
                    Label("Done", systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.system(size: 13, weight: .semibold))
                } else {
                    Button(action.0, action: action.1).buttonStyle(PillButtonStyle(prominent: false))
                }
            }
        }
    }
}

// MARK: - General

struct GeneralPane: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PaneHeader(eyebrow: "General", title: "Set it. Tap it. That's it.",
                       subtitle: "A few intentional choices. Then back to your day.")
            Card {
                SettingRow("Open at login", "Start Tapwise quietly when you log in.") {
                    Toggle("", isOn: Binding(get: { state.launchAtLogin }, set: { state.setLaunchAtLogin($0) })).labelsHidden().toggleStyle(.switch)
                }
            }
            SectionTitle("Appearance", "How Tapwise looks.")
            Card {
                if GlassTheme.available {
                    SettingRow("Liquid Glass theme", "Use Liquid Glass for buttons, the on-screen badge and floating panels.") {
                        Toggle("", isOn: $state.glassTheme).labelsHidden().toggleStyle(.switch)
                    }
                } else {
                    SettingRow("Liquid Glass theme", "Requires macOS 26.") {
                        Toggle("", isOn: .constant(false)).labelsHidden().toggleStyle(.switch).disabled(true)
                    }
                }
            }
            SectionTitle("Feedback", "How Tapwise lets you know it felt your tap.")
            Card {
                VStack(spacing: 14) {
                    SettingRow("On-screen badge", "A small confirmation appears when an action runs.") {
                        Toggle("", isOn: $state.showConfirmation).labelsHidden().toggleStyle(.switch)
                    }
                    Divider()
                    SettingRow("Sound", "Plays when a tap is recognized.") {
                        HStack {
                            Picker("", selection: $state.soundName) {
                                ForEach(AppState.soundNames, id: \.self) { Text($0).tag($0) }
                            }
                            .labelsHidden().frame(width: 120).disabled(!state.playSound)
                            .onChange(of: state.soundName) { _, n in NSSound(named: n)?.play() }
                            Toggle("", isOn: $state.playSound).labelsHidden().toggleStyle(.switch)
                        }
                    }
                    Divider()
                    SettingRow("Trackpad vibration", "A gentle haptic tick, felt when a finger is on the trackpad.") {
                        Toggle("", isOn: $state.haptic).labelsHidden().toggleStyle(.switch)
                    }
                }
            }
            SectionTitle("Smart pause", "Tapwise steps aside when a tap could get in the way.")
            Card {
                VStack(spacing: 14) {
                    SettingRow("While typing or clicking", "Taps that happen with key presses or clicks don't count.") {
                        Toggle("", isOn: $state.ignoreWhileTyping).labelsHidden().toggleStyle(.switch)
                    }
                    Divider()
                    SettingRow("During calls", "Paused while any app is using the microphone (mute-microphone still works).") {
                        Toggle("", isOn: $state.pauseDuringCalls).labelsHidden().toggleStyle(.switch)
                    }
                    Divider()
                    SettingRow("While presenting", "Paused during Keynote or PowerPoint slideshows, except Presenter actions.") {
                        Toggle("", isOn: $state.pauseWhilePresenting).labelsHidden().toggleStyle(.switch)
                    }
                    Divider()
                    SettingRow("In full-screen apps", "Paused while games and videos fill the screen.") {
                        Toggle("", isOn: $state.pauseInFullScreen).labelsHidden().toggleStyle(.switch)
                    }
                    if let reason = state.smartPauseReason {
                        Label("Last held back: \(reason.lowercased())", systemImage: "pause.circle.fill")
                            .font(.system(size: 12)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            SectionTitle("Actions", "")
            Card {
                SettingRow("Weather location", "Leave empty to use your approximate location.") {
                    TextField("e.g. London", text: $state.weatherCity).textFieldStyle(.roundedBorder).frame(width: 180)
                }
            }
        }
    }
}

struct SettingRow<C: View>: View {
    let title: String
    let subtitle: String
    let control: C
    init(_ title: String, _ subtitle: String, @ViewBuilder control: () -> C) {
        self.title = title; self.subtitle = subtitle; self.control = control()
    }
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .medium))
                if !subtitle.isEmpty {
                    Text(subtitle).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            control
        }
    }
}

struct SectionTitle: View {
    let title: String
    let subtitle: String
    init(_ title: String, _ subtitle: String) { self.title = title; self.subtitle = subtitle }
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 17, weight: .bold))
            if !subtitle.isEmpty { Text(subtitle).font(.system(size: 12)).foregroundStyle(.secondary) }
        }
        .padding(.top, 4)
    }
}

struct CompatibilityCard: View {
    let report: CompatibilityReport
    var body: some View {
        let ok = report.status == .supported
        Card {
            HStack(spacing: 14) {
                SymbolTile(symbol: ok ? "checkmark.seal.fill" : "exclamationmark.triangle.fill", color: ok ? .green : .orange, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(report.title).font(.system(size: 15, weight: .semibold))
                    Text(report.message).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Text("\(report.identifier) · \(report.osVersion)").font(.system(size: 11)).foregroundStyle(.tertiary)
                }
                Spacer()
            }
        }
    }
}

// MARK: - Permissions

struct PermissionsPane: View {
    @EnvironmentObject var state: AppState
    @State private var focusAccess = FocusWatcher.shared.hasAccess

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PaneHeader(eyebrow: "Permissions", title: "Designed to work on your Mac.",
                       subtitle: "Taps are detected entirely on your Mac. Nothing is recorded or sent anywhere.")
            if let c = state.compatibility { CompatibilityCard(report: c) }
            Card {
                VStack(spacing: 16) {
                    item("waveform.path.ecg", .pink, "Motion sensor",
                         state.sensorAvailable ? "Found and listening." : "Not found. Tapwise needs an Apple silicon MacBook.",
                         ok: state.sensorAvailable, button: nil)
                    Divider()
                    item("accessibility", .blue, "Accessibility · required",
                         "Presses shortcuts, controls media, arranges windows, and notices typing.",
                         ok: state.accessibilityGranted, button: ("Open Settings", openAccessibilitySettings))
                    Divider()
                    item("rectangle.dashed.badge.record", .purple, "Screen Recording · optional",
                         "Only for “Summarize what's on screen”. The screen is read on your Mac and never saved.",
                         ok: state.screenRecordingGranted, button: ("Allow", { CGRequestScreenCaptureAccess(); openPrivacySettings("Privacy_ScreenCapture") }))
                    Divider()
                    item("internaldrive.fill", .gray, "Full Disk Access · optional",
                         "Lets profiles switch with your Focus automatically. Without it, use a Shortcuts automation (see Profiles).",
                         ok: focusAccess, button: ("Open Settings", { openPrivacySettings("Privacy_AllFiles") }))
                    Divider()
                    item("applescript.fill", .gray, "Automation",
                         "macOS asks the first time you use Empty Trash or an Alfred workflow.", ok: nil, button: nil)
                }
            }
        }
        .onAppear { focusAccess = FocusWatcher.shared.hasAccess; state.refreshPermissions() }
    }

    private func item(_ symbol: String, _ color: Color, _ title: String, _ text: String, ok: Bool?, button: (String, () -> Void)?) -> some View {
        HStack(spacing: 12) {
            SymbolTile(symbol: symbol, color: color, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(text).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if ok == true {
                Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.system(size: 12, weight: .semibold))
            } else if let button {
                Button(button.0, action: button.1).buttonStyle(PillButtonStyle())
            }
        }
    }
}

// MARK: - About

struct AboutPane: View {
    var body: some View {
        VStack(spacing: 14) {
            MacBookTapIllustration().frame(width: 320).padding(.top, 20)
            SymbolTile(symbol: "hand.tap.fill", color: .accentColor, size: 56)
            Text("Tapwise").font(.system(size: 30, weight: .bold))
            Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
                .foregroundStyle(.secondary)
            Text("Your everyday shortcuts, right at your fingertips.\nGesture processing happens entirely on your Mac.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary).font(.system(size: 13))
        }
        .frame(maxWidth: .infinity)
    }
}
