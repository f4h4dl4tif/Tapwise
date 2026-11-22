import SwiftUI
import UniformTypeIdentifiers

/// Searchable, filterable grid of every action — the in-app version of the planned action library.
struct ActionLibraryView: View {
    @Binding var selection: ActionKind
    var allowNone: Bool
    var noneTitle = "Do nothing"
    var title = "Action library"
    var exclude: Set<ActionKind> = []
    @State private var query = ""
    @State private var category: ActionCategory?

    private var filtered: [ActionKind] {
        ActionKind.library.filter { k in
            !exclude.contains(k) && (category == nil || k.category == category) &&
            (query.isEmpty || k.title.localizedCaseInsensitiveContains(query) || k.category.rawValue.localizedCaseInsensitiveContains(query))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(title).font(.system(size: 17, weight: .bold))
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Find an action", text: $query).textFieldStyle(.plain)
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(Capsule().fill(Color.primary.opacity(0.06)))
                .frame(width: 220)
            }
            FlowLayout(spacing: 6) {
                chip("All categories", nil)
                ForEach(ActionCategory.allCases) { chip($0.rawValue, $0) }
            }
            Text("\(filtered.count) actions · Select one to assign it.").font(.system(size: 12)).foregroundStyle(.secondary)

            if allowNone && query.isEmpty && category == nil {
                tile(.none, title: noneTitle)
            }
            let groups = ActionCategory.allCases.compactMap { c -> (ActionCategory, [ActionKind])? in
                let items = filtered.filter { $0.category == c }
                return items.isEmpty ? nil : (c, items)
            }
            ForEach(groups, id: \.0) { group in
                VStack(alignment: .leading, spacing: 8) {
                    Label(group.0.rawValue, systemImage: group.0.symbol)
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(group.0.color)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 240), spacing: 8)], spacing: 8) {
                        ForEach(group.1) { tile($0) }
                    }
                }
                .padding(.top, 4)
            }
            if filtered.isEmpty {
                Text("No actions match “\(query)”.").foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(30)
            }
        }
    }

    private func chip(_ title: String, _ c: ActionCategory?) -> some View {
        let on = category == c
        return Button { withAnimation(.snappy(duration: 0.2)) { category = c } } label: {
            Text(title).font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 12).padding(.vertical, 5)
                .foregroundStyle(on ? Color.white : .primary)
                .background(Capsule().fill(on ? Color.accentColor : Color.primary.opacity(0.06)))
        }
        .buttonStyle(.plain)
    }

    private func tile(_ kind: ActionKind, title: String? = nil) -> some View {
        let on = selection == kind
        return Button { selection = kind } label: {
            HStack(spacing: 10) {
                SymbolTile(symbol: kind.symbol, color: kind.color, size: 28)
                Text(title ?? kind.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                Spacer(minLength: 0)
                if on { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor) }
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(on ? Color.accentColor.opacity(0.1) : Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(on ? Color.accentColor : Color.primary.opacity(0.07)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverLift(11)
        .help(kind.summary)
    }
}

/// Extra fields for actions that need them.
struct ActionParameterEditor: View {
    @Binding var config: ActionConfig
    @State private var shortcuts: [String] = []
    static let languages = ["English", "Arabic", "Chinese (Simplified)", "Dutch", "French", "German", "Hindi", "Italian",
                            "Japanese", "Korean", "Portuguese", "Russian", "Spanish", "Turkish", "Urdu"]

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    SymbolTile(symbol: config.kind.symbol, color: config.kind.color, size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(config.kind.title).font(.system(size: 14, weight: .semibold))
                        Text(config.kind.summary).font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    inlineControl
                }
                fullWidthControl
            }
        }
        .onAppear(perform: loadShortcuts)
        .onChange(of: config.kind) { _, _ in loadShortcuts() }
    }

    @ViewBuilder private var inlineControl: some View {
        switch config.kind {
        case .keyboardShortcut: ShortcutRecorder(combo: $config.keyCombo)
        case .openApp:
            HStack {
                if let p = config.appPath {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: p)).resizable().frame(width: 20, height: 20)
                    Text(FileManager.default.displayName(atPath: p)).font(.system(size: 13, weight: .medium))
                }
                Button(config.appPath == nil ? "Choose App…" : "Change…") { chooseApp() }.buttonStyle(PillButtonStyle())
            }
        case .translateSelection:
            Picker("", selection: Binding(get: { config.language ?? "English" }, set: { config.language = $0 })) {
                ForEach(Self.languages, id: \.self) { Text($0).tag($0) }
            }.labelsHidden().frame(width: 190)
        case .webhook:
            Picker("", selection: Binding(get: { config.method ?? "POST" }, set: { config.method = $0 })) {
                ForEach(["POST", "GET", "PUT", "PATCH", "DELETE"], id: \.self) { Text($0).tag($0) }
            }.labelsHidden().frame(width: 100)
        default: EmptyView()
        }
    }

    @ViewBuilder private var fullWidthControl: some View {
        switch config.kind {
        case .openURL:
            TextField("https://example.com", text: text(\.url)).textFieldStyle(.roundedBorder)
        case .raycast:
            TextField("raycast://extensions/raycast/system/toggle-system-appearance", text: text(\.url)).textFieldStyle(.roundedBorder)
            Text("In Raycast, right-click a command → Copy Deeplink, then paste it here.").font(.system(size: 11)).foregroundStyle(.secondary)
        case .runShortcut, .toggleFocus, .homeScene:
            HStack {
                TextField("Shortcut name", text: text(\.shortcutName)).textFieldStyle(.roundedBorder)
                Menu("Choose") {
                    ForEach(shortcuts, id: \.self) { name in Button(name) { config.shortcutName = name } }
                    if shortcuts.isEmpty { Text("No Shortcuts found") }
                }.fixedSize()
            }
            if config.kind == .toggleFocus {
                Text("Create a Shortcut that uses “Set Focus” → Toggle, then pick it here.").font(.system(size: 11)).foregroundStyle(.secondary)
            } else if config.kind == .homeScene {
                Text("In the Shortcuts app, make a Shortcut with “Control My Home” for your scene or light, then pick it here.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
        case .runScript:
            TextEditor(text: text(\.script))
                .font(.system(size: 12, design: .monospaced))
                .frame(height: 110)
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
            Text("Runs with zsh as you, using your login PATH. The first line of output is shown when it finishes.")
                .font(.system(size: 11)).foregroundStyle(.secondary)
        case .webhook:
            TextField("https://maker.ifttt.com/trigger/…", text: text(\.url)).textFieldStyle(.roundedBorder)
            if (config.method ?? "POST") != "GET" {
                TextField("Body (optional, e.g. {\"value1\": \"tap\"})", text: text(\.body)).textFieldStyle(.roundedBorder)
                    .font(.system(size: 12, design: .monospaced))
            }
        case .alfred:
            HStack {
                TextField("Workflow bundle ID", text: text(\.alfredWorkflow)).textFieldStyle(.roundedBorder)
                TextField("External trigger", text: text(\.alfredTrigger)).textFieldStyle(.roundedBorder)
            }
            Text("Add an External Trigger to your workflow in Alfred; its bundle ID is in the workflow's settings.")
                .font(.system(size: 11)).foregroundStyle(.secondary)
        case .chain:
            ChainEditor(steps: Binding(get: { config.steps ?? [] }, set: { config.steps = $0 }))
        default: EmptyView()
        }
    }

    private func text(_ kp: WritableKeyPath<ActionConfig, String?>) -> Binding<String> {
        Binding(get: { config[keyPath: kp] ?? "" }, set: { config[keyPath: kp] = $0 })
    }

    private func loadShortcuts() {
        guard [.runShortcut, .toggleFocus, .homeScene].contains(config.kind), shortcuts.isEmpty else { return }
        DispatchQueue.global().async {
            let names = SystemHelpers.shortcutNames()
            DispatchQueue.main.async { shortcuts = names }
        }
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url { config.appPath = url.path }
    }
}

/// Ordered list of actions with a pause before each.
struct ChainEditor: View {
    @Binding var steps: [ChainStep]
    @State private var adding = false
    @State private var newKind: ActionKind = .none
    @State private var expanded: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if steps.isEmpty {
                Text("No actions yet. Add the first one.").font(.system(size: 12)).foregroundStyle(.secondary)
            }
            ForEach(Array(steps.enumerated()), id: \.element.id) { i, step in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        Text("\(i + 1)").font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(.secondary).frame(width: 16)
                        SymbolTile(symbol: step.config.kind.symbol, color: step.config.kind.color, size: 24)
                        Text(step.config.displayTitle).font(.system(size: 13, weight: .medium)).lineLimit(1)
                        if step.config.isIncomplete { Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange) }
                        Spacer()
                        if i > 0 {
                            Stepper(value: $steps[i].delay, in: 0...10, step: 0.1) {
                                Text(String(format: "wait %.1fs", steps[i].delay)).font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                            }.fixedSize()
                        }
                        if step.config.kind.needsParameter {
                            Button { expanded = expanded == step.id ? nil : step.id } label: { Image(systemName: "slider.horizontal.3") }.buttonStyle(.borderless)
                        }
                        Button { move(i, -1) } label: { Image(systemName: "chevron.up") }.buttonStyle(.borderless).disabled(i == 0)
                        Button { move(i, 1) } label: { Image(systemName: "chevron.down") }.buttonStyle(.borderless).disabled(i == steps.count - 1)
                        Button { steps.remove(at: i) } label: { Image(systemName: "trash") }.buttonStyle(.borderless)
                    }
                    if expanded == step.id {
                        AnyView(ActionParameterEditor(config: $steps[i].config)).padding(.leading, 26)
                    }
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.04)))
            }
            Button { newKind = .none; adding = true } label: { Label("Add Action", systemImage: "plus") }.buttonStyle(PillButtonStyle(prominent: false))
        }
        .sheet(isPresented: $adding) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Add an action to the chain").font(.system(size: 17, weight: .bold))
                    Spacer()
                    Button("Cancel") { adding = false }
                    Button("Add") {
                        let step = ChainStep(config: ActionConfig(kind: newKind))
                        steps.append(step)
                        if newKind.needsParameter { expanded = step.id }
                        adding = false
                    }.buttonStyle(PillButtonStyle()).disabled(newKind == .none)
                }
                ScrollView { ActionLibraryView(selection: $newKind, allowNone: false, exclude: [.chain]) }
            }
            .padding(20)
            .frame(width: 640, height: 560)
        }
    }

    private func move(_ i: Int, _ d: Int) {
        let j = i + d
        guard steps.indices.contains(j) else { return }
        steps.swapAt(i, j)
    }
}

/// Click, then press a key combination to record it.
struct ShortcutRecorder: View {
    @Binding var combo: KeyCombo?
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        Button {
            recording ? stop() : start()
        } label: {
            Text(recording ? "Press keys…" : (combo?.display ?? "Record Shortcut"))
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .frame(minWidth: 130)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(recording ? Color.accentColor.opacity(0.15) : Color.primary.opacity(0.06)))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(recording ? Color.accentColor : .clear))
        }
        .buttonStyle(.plain)
        .onDisappear { stop() }
    }

    private func start() {
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            if e.keyCode == 53 && e.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty { stop(); return nil } // Esc cancels
            let mods = e.modifierFlags.intersection([.command, .option, .control, .shift, .function])
            combo = KeyCombo(keyCode: e.keyCode, modifiers: mods.rawValue,
                             display: KeySender.displayString(keyCode: e.keyCode, modifiers: mods, characters: e.charactersIgnoringModifiers))
            stop()
            return nil
        }
    }

    private func stop() {
        recording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
