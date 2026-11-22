import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if !state.sensorAvailable {
                notice(symbol: "exclamationmark.triangle.fill", color: .orange,
                       text: "No motion sensor found. Tapwise needs an Apple silicon MacBook.")
            } else if !state.accessibilityGranted {
                Button { openAccessibilitySettings() } label: {
                    notice(symbol: "lock.shield.fill", color: .blue, text: "Allow Accessibility access so Tapwise can run actions. Click to open Settings.")
                }.buttonStyle(.plain)
            }
            profilePicker
            gestures
            if let reason = state.smartPauseReason {
                Label(reason, systemImage: "pause.circle").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            pauseRow
            Divider().opacity(0.6)
            footer
        }
        .padding(16)
        .frame(width: 320)
    }

    private var header: some View {
        HStack(spacing: 11) {
            SymbolTile(symbol: "hand.tap.fill", color: state.isListening ? .accentColor : .gray, size: 36)
                .overlay(alignment: .bottomTrailing) {
                    Circle().fill(statusColor).frame(width: 11, height: 11)
                        .overlay(Circle().strokeBorder(Color(nsColor: .windowBackgroundColor), lineWidth: 2))
                        .offset(x: 3, y: 3)
                }
            VStack(alignment: .leading, spacing: 1) {
                Text("Tapwise").font(.system(size: 15, weight: .bold))
                Text(statusText).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: Binding(get: { state.enabled && !state.isPaused },
                                      set: { on in if on { state.resume() } else { state.enabled = false } }))
                .toggleStyle(.switch).labelsHidden().controlSize(.small).tint(.accentColor)
        }
    }

    private var statusColor: Color {
        if !state.sensorAvailable || !state.enabled { return .gray }
        if state.isPaused || state.smartPauseReason != nil { return .orange }
        return .green
    }

    private var statusText: String {
        if !state.sensorAvailable { return "Unavailable on this Mac" }
        if !state.enabled { return "Off" }
        if let until = state.pausedUntil, state.isPaused {
            return until == .distantFuture ? "Paused" : "Paused until \(until.formatted(date: .omitted, time: .shortened))"
        }
        return "Listening for taps"
    }

    private var profilePicker: some View {
        HStack(spacing: 6) {
            ForEach(state.profiles.prefix(4)) { p in
                let on = p.id == state.activeProfileID
                Button { state.activate(p.id) } label: {
                    VStack(spacing: 3) {
                        Image(systemName: p.symbol).font(.system(size: 13, weight: .semibold))
                        Text(p.name).font(.system(size: 10, weight: .medium)).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 7)
                    .foregroundStyle(on ? Color.white : .primary)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? Color.accentColor : Color.primary.opacity(0.045)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if state.profiles.count > 4 {
                Menu {
                    ForEach(state.profiles.dropFirst(4)) { p in Button(p.name) { state.activate(p.id) } }
                } label: { Image(systemName: "ellipsis") }.menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width: 28)
            }
        }
    }

    private var shownGestures: [Gesture] {
        let assigned = state.assignedGestures
        let list = Gesture.allCases.filter { assigned.contains($0) && state.activeProfile.action(for: $0).kind != .none }
        return list.isEmpty ? [.doubleTap] : list
    }

    private var gestures: some View {
        VStack(spacing: 0) {
            ForEach(shownGestures) { g in
                let config = state.activeProfile.action(for: g)
                Button {
                    AppDelegate.shared.openSettings(.gestures)
                } label: {
                    HStack(spacing: 10) {
                        SymbolTile(symbol: config.kind.symbol, color: config.kind.color, size: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(g.shortTitle).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                            Text(config.kind == .none ? "Not set" : config.displayTitle)
                                .font(.system(size: 13, weight: .semibold)).lineLimit(1)
                                .foregroundStyle(config.kind == .none ? .secondary : .primary)
                        }
                        Spacer()
                        RhythmGlyph(gesture: g, knock: state.knock, color: .secondary.opacity(0.6), dot: 4)
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if g != shownGestures.last { Divider().padding(.leading, 48) }
            }
        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.045)))
        .overlay(alignment: .bottomTrailing) { EmptyView() }
        .overlay(alignment: .bottom) {
            if let last = state.lastTrigger {
                Text("Last: \(last.title) · \(last.date.formatted(.relative(presentation: .named)))")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .offset(y: 20)
            }
        }
        .padding(.bottom, state.lastTrigger == nil ? 0 : 16)
    }

    private var pauseRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            if state.isPaused || !state.enabled {
                Button("Resume") { state.resume() }.buttonStyle(PillButtonStyle())
            } else {
                Text("Pause").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    pauseButton("15 min") { state.pause(minutes: 15) }
                    pauseButton("1 hour") { state.pause(minutes: 60) }
                    pauseButton("Until resumed") { state.pause(minutes: nil) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func pauseButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                .frame(maxWidth: .infinity).padding(.vertical, 6)
                .foregroundStyle(Color.accentColor)
                .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var footer: some View {
        HStack {
            Button { AppDelegate.shared.openSettings() } label: {
                Label("Settings…", systemImage: "gearshape")
            }
            .buttonStyle(.plain).keyboardShortcut(",")
            Spacer()
            Button("Quit Tapwise") { NSApp.terminate(nil) }.buttonStyle(.plain).foregroundStyle(.secondary).keyboardShortcut("q")
        }
        .font(.system(size: 12, weight: .medium))
    }

    private func notice(symbol: String, color: Color, text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(color)
            Text(text).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(color.opacity(0.1)))
    }
}
