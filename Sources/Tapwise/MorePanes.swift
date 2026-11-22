import SwiftUI
import Charts

// MARK: - Profiles

struct ProfilesPane: View {
    @EnvironmentObject var state: AppState
    static let symbols = ["hand.tap.fill", "briefcase.fill", "gamecontroller.fill", "play.rectangle.fill", "house.fill", "moon.fill",
                          "book.fill", "music.note", "paintbrush.fill", "laptopcomputer", "airplane", "figure.run", "cup.and.saucer.fill", "star.fill"]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PaneHeader(eyebrow: "Profiles", title: "The right taps for the moment.",
                       subtitle: "Each profile has its own gestures and app rules. Switch from the menu bar, on a schedule, or with your Focus.")
            ForEach(state.profiles) { p in profileCard(p) }
                .animation(.snappy(duration: 0.2), value: state.profiles.count)
            HStack {
                Button { addProfile() } label: { Label("New Profile", systemImage: "plus") }.buttonStyle(PillButtonStyle())
                Spacer()
            }
            focusHelp
        }
    }

    private func binding(_ id: UUID) -> Binding<Profile> {
        Binding(get: { state.profiles.first { $0.id == id } ?? state.profiles[0] },
                set: { new in if let i = state.profileIndex(id) { state.profiles[i] = new } })
    }

    private func profileCard(_ p: Profile) -> some View {
        let b = binding(p.id)
        let active = p.id == state.activeProfileID
        return Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Menu {
                        ForEach(Self.symbols, id: \.self) { sym in Button { b.wrappedValue.symbol = sym } label: { Image(systemName: sym) } }
                    } label: { SymbolTile(symbol: p.symbol, color: active ? .accentColor : .gray, size: 38) }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                    .help("Change icon")
                    TextField("Name", text: b.name).textFieldStyle(.plain).font(.system(size: 17, weight: .bold))
                    Spacer()
                    if active {
                        Label("Active", systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.system(size: 12, weight: .semibold))
                    } else {
                        Button("Make Active") { state.activate(p.id) }.buttonStyle(PillButtonStyle(prominent: false))
                    }
                    Menu {
                        Button("Duplicate") { duplicate(p) }
                        Button("Copy Shortcuts Link") { copyLink(p) }
                        Divider()
                        Button("Delete", role: .destructive) { delete(p) }.disabled(state.profiles.count <= 1)
                    } label: { Image(systemName: "ellipsis.circle").font(.system(size: 16)) }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                }
                summary(p)
                Divider()
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("Switch on a schedule", isOn: b.schedule.enabled).toggleStyle(.switch).font(.system(size: 13, weight: .medium))
                        if p.schedule.enabled {
                            HStack(spacing: 4) {
                                ForEach(1...7, id: \.self) { d in
                                    let on = p.schedule.days.contains(d)
                                    Button(Calendar.current.veryShortWeekdaySymbols[d - 1]) {
                                        if on { b.wrappedValue.schedule.days.remove(d) } else { b.wrappedValue.schedule.days.insert(d) }
                                    }
                                    .buttonStyle(.plain).font(.system(size: 11, weight: .semibold))
                                    .frame(width: 24, height: 24)
                                    .background(Circle().fill(on ? Color.accentColor : Color.primary.opacity(0.07)))
                                    .foregroundStyle(on ? Color.white : .primary)
                                }
                            }
                            HStack {
                                DatePicker("From", selection: time(b, \.schedule.start), displayedComponents: .hourAndMinute)
                                DatePicker("to", selection: time(b, \.schedule.end), displayedComponents: .hourAndMinute)
                            }.font(.system(size: 12)).fixedSize()
                        }
                    }
                    Spacer()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Switch with Focus").font(.system(size: 13, weight: .medium))
                        TextField("Focus name, e.g. Work", text: Binding(get: { p.focusName ?? "" }, set: { b.wrappedValue.focusName = $0.isEmpty ? nil : $0 }))
                            .textFieldStyle(.roundedBorder).frame(width: 200)
                    }
                }
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(active ? Color.accentColor.opacity(0.6) : .clear, lineWidth: 1.5))
    }

    private func summary(_ p: Profile) -> some View {
        let assigned = Gesture.allCases.filter { p.action(for: $0).kind != .none }
        return VStack(alignment: .leading, spacing: 4) {
            if assigned.isEmpty {
                Text("No gestures assigned yet.").font(.system(size: 12)).foregroundStyle(.secondary)
            }
            ForEach(assigned) { g in
                HStack(spacing: 6) {
                    Image(systemName: g.symbol).frame(width: 16).foregroundStyle(.secondary)
                    Text(g.shortTitle).foregroundStyle(.secondary)
                    Image(systemName: "arrow.right").font(.system(size: 9)).foregroundStyle(.tertiary)
                    Text(p.action(for: g).displayTitle)
                }.font(.system(size: 12))
            }
            if !p.appRules.isEmpty {
                Text("App rules: " + p.appRules.map(\.appName).joined(separator: ", ")).font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }

    private var focusHelp: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Label("Switching with Focus", systemImage: "moon.fill").font(.system(size: 14, weight: .semibold))
                if FocusWatcher.shared.hasAccess {
                    Text("Tapwise can see your Focus. Current Focus: \(state.currentFocus ?? "none"). Type a Focus name on a profile to link them.")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                } else {
                    Text("Either give Tapwise Full Disk Access (Permissions) so it can see your Focus, or add a Shortcuts automation: Shortcuts → Automation → New → Focus → choose a Focus → “Open URL” with the profile's link (⋯ → Copy Shortcuts Link).")
                        .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func time(_ b: Binding<Profile>, _ kp: WritableKeyPath<Profile, Int>) -> Binding<Date> {
        Binding(get: {
            Calendar.current.date(bySettingHour: b.wrappedValue[keyPath: kp] / 60, minute: b.wrappedValue[keyPath: kp] % 60, second: 0, of: Date()) ?? Date()
        }, set: { d in
            let c = Calendar.current.dateComponents([.hour, .minute], from: d)
            b.wrappedValue[keyPath: kp] = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        })
    }

    private func addProfile() { state.profiles.append(Profile(name: "New Profile", symbol: "star.fill")) }
    private func duplicate(_ p: Profile) {
        var copy = p
        copy.id = UUID(); copy.name = p.name + " Copy"; copy.schedule.enabled = false
        copy.appRules = p.appRules.map { var r = $0; r.id = UUID(); return r }
        state.profiles.append(copy)
    }
    private func delete(_ p: Profile) {
        guard state.profiles.count > 1 else { return }
        state.profiles.removeAll { $0.id == p.id }
        if state.activeProfileID == p.id { state.activeProfileID = state.profiles[0].id }
    }
    private func copyLink(_ p: Profile) {
        NSPasteboard.general.clearContents()
        let name = p.name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? p.name
        NSPasteboard.general.setString("tapwise://profile/\(name)", forType: .string)
        HUD.shared.show(symbol: "link", text: "Link copied", caption: p.name)
    }
}

// MARK: - Stats

struct StatsPane: View {
    @ObservedObject private var stats = StatsStore.shared

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let week = cal.date(byAdding: .day, value: -6, to: today)!
        VStack(alignment: .leading, spacing: 20) {
            PaneHeader(eyebrow: "Stats", title: "Small gesture. Real time back.",
                       subtitle: "How often you tap, what you use most, and roughly how much time it saves.")
            HStack(spacing: 10) {
                tile("Today", "\(stats.count(since: today))", "taps")
                tile("This week", "\(stats.count(since: week))", "taps")
                tile("All time", "\(stats.entries.count)", "taps")
                tile("Time saved", format(stats.secondsSaved()), "estimated")
            }
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Last 14 days").font(.system(size: 14, weight: .semibold))
                    Chart(stats.daily(14), id: \.day) { d in
                        BarMark(x: .value("Day", d.day, unit: .day), y: .value("Taps", d.count))
                            .foregroundStyle(Color.accentColor.gradient)
                            .cornerRadius(4)
                    }
                    .chartXAxis { AxisMarks(values: .stride(by: .day, count: 2)) { _ in AxisValueLabel(format: .dateTime.weekday(.abbreviated)) } }
                    .frame(height: 160)
                    .overlay {
                        if stats.entries.isEmpty {
                            VStack(spacing: 6) {
                                Image(systemName: "hand.tap").font(.system(size: 26)).foregroundStyle(.tertiary)
                                Text("Your taps will show up here.").font(.system(size: 12)).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            HStack(alignment: .top, spacing: 10) {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Top actions").font(.system(size: 14, weight: .semibold))
                        let top = stats.topActions(6)
                        if top.isEmpty { Text("Tap a few times to see stats here.").font(.system(size: 12)).foregroundStyle(.secondary) }
                        ForEach(top, id: \.kind) { item in
                            HStack(spacing: 8) {
                                SymbolTile(symbol: item.kind.symbol, color: item.kind.color, size: 22)
                                Text(item.kind.title).font(.system(size: 12)).lineLimit(1)
                                Spacer()
                                Text("\(item.count)").font(.system(size: 12, weight: .semibold, design: .rounded))
                            }
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Gestures").font(.system(size: 14, weight: .semibold))
                        let g = stats.gestureCounts()
                        if g.isEmpty { Text("No gestures yet.").font(.system(size: 12)).foregroundStyle(.secondary) }
                        ForEach(g, id: \.gesture) { item in
                            HStack(spacing: 8) {
                                Image(systemName: item.gesture.symbol).frame(width: 22).foregroundStyle(Color.accentColor)
                                Text(item.gesture.shortTitle).font(.system(size: 12))
                                Spacer()
                                Text("\(item.count)").font(.system(size: 12, weight: .semibold, design: .rounded))
                            }
                        }
                    }
                }
            }
            HStack {
                Text("Time saved is an estimate per action (e.g. 3 s for a screenshot, 20 s for an Apple Intelligence summary).")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                Button("Reset Stats") { stats.reset() }.buttonStyle(.plain).foregroundStyle(.red).font(.system(size: 12, weight: .medium))
            }
        }
    }

    private func tile(_ title: String, _ value: String, _ caption: String) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                Text(value).font(.system(size: 26, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6)
                Text(caption).font(.system(size: 11)).foregroundStyle(.tertiary)
            }
        }
    }

    private func format(_ seconds: Double) -> String {
        let s = Int(seconds)
        if s < 60 { return "\(s)s" }
        if s < 3600 { return "\(s / 60)m \(s % 60)s" }
        return "\(s / 3600)h \((s % 3600) / 60)m"
    }
}

// MARK: - Accessibility

struct AccessibilityPane: View {
    @EnvironmentObject var state: AppState
    @State private var adding = false
    @State private var newKind: ActionKind = .none

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PaneHeader(eyebrow: "Accessibility", title: "Easy to reach. Easy to use.",
                       subtitle: "Gentler taps, more time between them, spoken feedback, and a menu you can run with one hand.")
            Card {
                VStack(spacing: 14) {
                    SettingRow("Accessibility mode", "Allows slower taps (up to 1.2 s apart) and turns on the options below.") {
                        Toggle("", isOn: $state.accessibilityMode).labelsHidden().toggleStyle(.switch)
                    }
                    if state.accessibilityMode {
                        Divider()
                        SettingRow("Speak actions", "Says the name of each action as it runs.") {
                            Toggle("", isOn: $state.speakActions).labelsHidden().toggleStyle(.switch)
                        }
                        Divider()
                        SettingRow("Large confirmation", "A bigger badge that stays on screen longer.") {
                            Toggle("", isOn: $state.largeConfirmation).labelsHidden().toggleStyle(.switch)
                        }
                        Divider()
                        SettingRow("Tap strength", String(format: "Now %.3f g. Lower means a softer tap is enough.", state.threshold)) {
                            HStack {
                                Button("Gentle") { state.threshold = 0.025 }.buttonStyle(PillButtonStyle(prominent: false))
                                Button("Very gentle") { state.threshold = 0.014 }.buttonStyle(PillButtonStyle(prominent: false))
                            }
                        }
                        Divider()
                        SettingRow("Time between taps", "\(Int(state.tapWindow * 1000)) ms") {
                            Slider(value: $state.tapWindow, in: 0.3...1.2).frame(width: 200)
                        }
                    }
                }
            }
            SectionTitle("One-hand menu", "A menu steps through your favorite actions by itself. Tap once to run the highlighted one, double-tap to close.")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Open the menu with").font(.system(size: 13, weight: .medium))
                        let assignedTo = Gesture.allCases.filter { state.activeProfile.action(for: $0).kind == .scanMenu }
                        Text(assignedTo.isEmpty ? "no gesture yet" : assignedTo.map(\.title).joined(separator: ", "))
                            .font(.system(size: 13)).foregroundStyle(.secondary)
                        Spacer()
                        Button("Use Single Tap") {
                            if let i = state.profileIndex(state.activeProfileID) {
                                state.profiles[i].actions[Gesture.singleTap.rawValue] = ActionConfig(kind: .scanMenu)
                            }
                        }.buttonStyle(PillButtonStyle(prominent: false))
                        Button("Preview") { ScanMenu.shared.open() }.buttonStyle(PillButtonStyle())
                    }
                    SettingRow("Speed", String(format: "Moves every %.1f seconds", state.scanInterval)) {
                        Slider(value: $state.scanInterval, in: 0.8...4).frame(width: 200)
                    }
                    Divider()
                    ForEach(Array(state.scanItems.enumerated()), id: \.offset) { i, item in
                        HStack(spacing: 10) {
                            SymbolTile(symbol: item.kind.symbol, color: item.kind.color, size: 26)
                            Text(item.displayTitle).font(.system(size: 13, weight: .medium))
                            Spacer()
                            Button { if i > 0 { state.scanItems.swapAt(i, i - 1) } } label: { Image(systemName: "chevron.up") }.buttonStyle(.borderless).disabled(i == 0)
                            Button { if i < state.scanItems.count - 1 { state.scanItems.swapAt(i, i + 1) } } label: { Image(systemName: "chevron.down") }
                                .buttonStyle(.borderless).disabled(i == state.scanItems.count - 1)
                            Button { state.scanItems.remove(at: i) } label: { Image(systemName: "trash") }.buttonStyle(.borderless)
                        }
                    }
                    Button { newKind = .none; adding = true } label: { Label("Add Action", systemImage: "plus") }
                        .buttonStyle(PillButtonStyle(prominent: false)).disabled(state.scanItems.count >= 8)
                }
            }
        }
        .sheet(isPresented: $adding) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Add to the one-hand menu").font(.system(size: 17, weight: .bold))
                    Spacer()
                    Button("Cancel") { adding = false }
                    Button("Add") { state.scanItems.append(ActionConfig(kind: newKind)); adding = false }
                        .buttonStyle(PillButtonStyle()).disabled(newKind == .none)
                }
                Text("Actions that need setting up (like Open an application) can be added from a gesture instead.").font(.system(size: 12)).foregroundStyle(.secondary)
                ScrollView {
                    ActionLibraryView(selection: $newKind, allowNone: false,
                                      exclude: Set(ActionKind.library.filter { $0.needsParameter && $0 != .translateSelection } + [.scanMenu]))
                }
            }
            .padding(20)
            .frame(width: 640, height: 560)
        }
    }
}

// MARK: - Sync & Backup

struct SyncPane: View {
    @EnvironmentObject var state: AppState
    @ObservedObject private var sync = SyncManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PaneHeader(eyebrow: "Sync & Backup", title: "Your taps, on every Mac.",
                       subtitle: "Back up your profiles to a file, or keep your Macs in step through iCloud Drive.")
            Card {
                VStack(spacing: 14) {
                    SettingRow("Sync with iCloud Drive", sync.iCloudAvailable
                               ? "Profiles and preferences sync through iCloud Drive/Tapwise. Calibration stays on each Mac."
                               : "Turn on iCloud Drive in System Settings → Apple Account → iCloud to use this.") {
                        Toggle("", isOn: $state.iCloudSync).labelsHidden().toggleStyle(.switch).disabled(!sync.iCloudAvailable)
                    }
                    if !sync.status.isEmpty {
                        Label(sync.status, systemImage: "icloud").font(.system(size: 12)).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Divider()
                    SettingRow("Back up to a file", "Everything, including calibration. Import it on another Mac or after reinstalling.") {
                        HStack {
                            Button("Import…") { sync.importFromFile() }.buttonStyle(PillButtonStyle(prominent: false))
                            Button("Export…") { sync.exportToFile() }.buttonStyle(PillButtonStyle())
                        }
                    }
                }
            }
            SectionTitle("Widget & Control Center", "Turn Tapwise on and off without opening it.")
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Widget: right-click the desktop → Edit Widgets → search “Tapwise”. Click it to turn Tapwise on or off; the larger size switches profiles.", systemImage: "square.grid.2x2")
                    Label("Control Center (macOS 26 or later): open Control Center → Edit Controls → add “Tapwise”.", systemImage: "switch.2")
                }
                .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            SectionTitle("Links", "Use these in Shortcuts, Raycast, Alfred, or Stream Deck.")
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach([("tapwise://toggle", "Turn on or off"), ("tapwise://pause?minutes=30", "Pause for 30 minutes"),
                             ("tapwise://resume", "Resume"), ("tapwise://profile/Work", "Switch to the Work profile"),
                             ("tapwise://trigger/doubleTap", "Run the double-tap action")], id: \.0) { link, what in
                        HStack {
                            Text(link).font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
                            Spacer()
                            Text(what).font(.system(size: 12)).foregroundStyle(.secondary)
                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(link, forType: .string)
                                HUD.shared.show(symbol: "doc.on.doc", text: "Link copied", caption: "Tapwise")
                            } label: { Image(systemName: "doc.on.doc") }.buttonStyle(.borderless).help("Copy")
                        }
                    }
                }
            }
        }
    }
}
