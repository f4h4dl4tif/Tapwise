import SwiftUI
import UniformTypeIdentifiers

struct GesturesPane: View {
    @EnvironmentObject var state: AppState
    @State private var editingProfile: UUID?
    @State private var ruleID: UUID?
    @State private var gesture: Gesture = .doubleTap

    private var profileID: UUID { editingProfile ?? state.activeProfileID }
    private var pi: Int? { state.profileIndex(profileID) }
    private var rules: [AppRule] { pi.map { state.profiles[$0].appRules } ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PaneHeader(eyebrow: "Gestures", title: "One gesture. \(ActionKind.library.count) possibilities.",
                       subtitle: "Pick a profile and gesture, then choose what it does. Add apps to make a gesture do something different there.")
            profileBar
            scopeBar
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(Gesture.allCases) { gestureCard($0) }
            }
            detail
        }
    }

    // MARK: Profile & app scope

    private var profileBar: some View {
        HStack(spacing: 8) {
            Text("Profile").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
            ForEach(state.profiles) { p in
                chip(p.name, symbol: p.symbol, on: p.id == profileID, badge: p.id == state.activeProfileID ? "Active" : nil) {
                    editingProfile = p.id; ruleID = nil
                }
            }
            Spacer()
            if profileID != state.activeProfileID {
                Button("Make Active") { state.activate(profileID) }.buttonStyle(PillButtonStyle(prominent: false))
            }
        }
    }

    private var scopeBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Text("Apps").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                chip("All apps", symbol: "square.grid.2x2", on: ruleID == nil) { ruleID = nil }
                ForEach(rules) { r in
                    HStack(spacing: 0) {
                        Button { ruleID = r.id } label: {
                            HStack(spacing: 6) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: r.appPath)).resizable().frame(width: 16, height: 16)
                                Text(r.appName).font(.system(size: 12, weight: .medium))
                            }
                            .padding(.leading, 10).padding(.trailing, ruleID == r.id ? 4 : 12).padding(.vertical, 5)
                        }.buttonStyle(.plain)
                        if ruleID == r.id {
                            Button { removeRule(r.id) } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.white.opacity(0.8)) }
                                .buttonStyle(.plain).padding(.trailing, 8).help("Remove \(r.appName)")
                        }
                    }
                    .foregroundStyle(ruleID == r.id ? Color.white : .primary)
                    .background(Capsule().fill(ruleID == r.id ? Color.accentColor : Color.primary.opacity(0.06)))
                }
                Button { addRule() } label: { Label("Add App…", systemImage: "plus") }.buttonStyle(PillButtonStyle(prominent: false))
            }
        }
    }

    private func chip(_ title: String, symbol: String, on: Bool, badge: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 11))
                Text(title).font(.system(size: 12, weight: .medium))
                if let badge {
                    Text(badge).font(.system(size: 9, weight: .bold)).padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(on ? Color.white.opacity(0.25) : Color.green.opacity(0.2)))
                        .foregroundStyle(on ? Color.white : .green)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 5)
            .foregroundStyle(on ? Color.white : .primary)
            .background(Capsule().fill(on ? Color.accentColor : Color.primary.opacity(0.06)))
        }
        .buttonStyle(.plain)
    }

    private func addRule() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url, let pi,
              let bundleID = Bundle(url: url)?.bundleIdentifier else { return }
        if let existing = state.profiles[pi].appRules.first(where: { $0.bundleID == bundleID }) { ruleID = existing.id; return }
        let rule = AppRule(bundleID: bundleID, appName: FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""), appPath: url.path)
        state.profiles[pi].appRules.append(rule)
        ruleID = rule.id
    }

    private func removeRule(_ id: UUID) {
        guard let pi else { return }
        state.profiles[pi].appRules.removeAll { $0.id == id }
        ruleID = nil
    }

    // MARK: Config access

    private func config(_ g: Gesture) -> ActionConfig {
        guard let pi else { return ActionConfig() }
        if let ruleID, let r = state.profiles[pi].appRules.first(where: { $0.id == ruleID }) {
            return r.actions[g.rawValue] ?? ActionConfig()
        }
        return state.profiles[pi].action(for: g)
    }

    private func setConfig(_ c: ActionConfig, _ g: Gesture) {
        guard let pi else { return }
        if let ruleID, let ri = state.profiles[pi].appRules.firstIndex(where: { $0.id == ruleID }) {
            state.profiles[pi].appRules[ri].actions[g.rawValue] = c.kind == .none ? nil : c
        } else {
            state.profiles[pi].actions[g.rawValue] = c.kind == .none ? nil : c
        }
    }

    // MARK: Cards

    private func gestureCard(_ g: Gesture) -> some View {
        let c = config(g)
        let selected = gesture == g
        let fallback = ruleID != nil && c.kind == .none ? state.profiles[pi ?? 0].action(for: g) : nil
        return Button { withAnimation(.snappy(duration: 0.2)) { gesture = g } } label: {
            HStack(spacing: 10) {
                SymbolTile(symbol: (fallback ?? c).kind == .none ? g.symbol : (fallback ?? c).kind.symbol,
                           color: c.kind == .none ? .gray.opacity(0.45) : c.kind.color, size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(g.shortTitle).font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(selected ? Color.accentColor : .secondary).lineLimit(1)
                        if g.isExperimental {
                            Text("BETA").font(.system(size: 7, weight: .heavy)).padding(.horizontal, 3).padding(.vertical, 1)
                                .background(Capsule().fill(Color.orange.opacity(0.2))).foregroundStyle(.orange)
                        }
                    }
                    Text(c.kind != .none ? c.displayTitle : fallback.map { $0.kind == .none ? "Not set" : $0.displayTitle } ?? "Not set")
                        .font(.system(size: 13, weight: .semibold)).lineLimit(1)
                        .foregroundStyle(c.kind == .none ? .secondary : .primary)
                    Text(statusLine(g, c, fallback: fallback)).font(.system(size: 10.5))
                        .foregroundStyle(statusIsWarning(g, c) ? .orange : .secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                RhythmGlyph(gesture: g, knock: state.knock, color: selected ? .accentColor : .secondary.opacity(0.7), dot: 5)
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(selected ? Color.accentColor.opacity(0.08) : Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.07), lineWidth: selected ? 1.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverLift(12)
    }

    private func statusIsWarning(_ g: Gesture, _ c: ActionConfig) -> Bool {
        c.isIncomplete || (c.kind != .none && ((g == .knock && state.knock == nil) ||
                                               ([.leftDoubleTap, .rightDoubleTap].contains(g) && state.sideModel == nil)))
    }

    private func statusLine(_ g: Gesture, _ c: ActionConfig, fallback: ActionConfig?) -> String {
        if c.isIncomplete { return "Finish setting this up below" }
        if g == .knock && state.knock == nil { return "Record your rhythm first" }
        if [.leftDoubleTap, .rightDoubleTap].contains(g) && state.sideModel == nil { return "Teach left and right in Calibration" }
        if fallback != nil { return "Uses the profile's action" }
        if c.kind == .none { return "Off" }
        if let app = ruleID.flatMap({ id in rules.first { $0.id == id } }) { return "Only in \(app.appName)" }
        return c.kind.category.rawValue
    }

    // MARK: Detail

    @ViewBuilder private var detail: some View {
        let binding = Binding(get: { config(gesture) }, set: { setConfig($0, gesture) })
        Divider().padding(.vertical, 2)
        Card {
            HStack(alignment: .top, spacing: 12) {
                SymbolTile(symbol: gesture.symbol, color: .accentColor, size: 38)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 10) {
                        Text(gesture.title).font(.system(size: 16, weight: .bold))
                        RhythmGlyph(gesture: gesture, knock: state.knock, dot: 7)
                    }
                    Text(gesture.summary).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                if binding.wrappedValue.kind != .none {
                    Button("Try it") { TapEngine.shared.run(binding.wrappedValue, gesture: gesture) }.buttonStyle(PillButtonStyle(prominent: false))
                }
            }
        }
        if gesture == .knock { KnockRecorder() }
        if binding.wrappedValue.kind.needsParameter {
            ActionParameterEditor(config: binding)
        }
        ActionLibraryView(selection: Binding(get: { binding.wrappedValue.kind },
                                             set: { kind in
                                                 var c = binding.wrappedValue
                                                 if c.kind != kind {
                                                     c.kind = kind
                                                     if kind == .toggleFocus && (c.shortcutName ?? "").isEmpty { c.shortcutName = "Toggle Focus" }
                                                 }
                                                 binding.wrappedValue = c
                                             }),
                          allowNone: true, noneTitle: ruleID == nil ? "Do nothing" : "Use the profile's action",
                          title: "Choose an action for \(gesture.shortTitle.lowercased())")
    }
}

/// Records a custom rhythm of 3–6 taps for the Knock pattern gesture.
struct KnockRecorder: View {
    @EnvironmentObject var state: AppState
    @State private var recording = false
    @State private var message = ""

    var body: some View {
        Card {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your rhythm").font(.system(size: 14, weight: .semibold))
                    if let k = state.knock {
                        rhythm(k)
                    } else {
                        Text("Not recorded yet.").font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    if !message.isEmpty { Text(message).font(.system(size: 12)).foregroundStyle(recording ? Color.accentColor : .secondary) }
                }
                Spacer()
                Button(recording ? "Cancel" : (state.knock == nil ? "Record Rhythm" : "Record Again")) {
                    recording ? stop("") : start()
                }.buttonStyle(PillButtonStyle(prominent: !recording))
            }
        }
        .onDisappear { if recording { stop("") } }
    }

    private func rhythm(_ k: KnockPattern) -> some View {
        HStack(spacing: 0) {
            Circle().fill(Color.accentColor).frame(width: 12, height: 12)
            ForEach(Array(k.intervals.enumerated()), id: \.offset) { _, gap in
                Rectangle().fill(Color.accentColor.opacity(0.3)).frame(width: max(8, CGFloat(gap) * 120), height: 2)
                Circle().fill(Color.accentColor).frame(width: 12, height: 12)
            }
        }
    }

    private func start() {
        recording = true
        message = "Tap your rhythm on the palm rest now (3 to 6 taps)…"
        TapEngine.shared.sequenceSink = { taps in
            guard taps.count >= 3 else { message = "That was \(taps.count) tap\(taps.count == 1 ? "" : "s"). Use 3 to 6 taps."; return }
            let times = taps.map(\.time)
            state.knock = KnockPattern(intervals: zip(times.dropFirst(), times).map { $0 - $1 })
            stop("Saved a \(taps.count)-tap rhythm. Assign an action to Knock pattern below.")
        }
    }

    private func stop(_ msg: String) {
        recording = false
        message = msg
        TapEngine.shared.sequenceSink = nil
    }
}
