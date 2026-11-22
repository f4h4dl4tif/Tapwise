import SwiftUI

/// Guided calibration: measures resting noise, typing vibration, and the user's own taps,
/// then places the threshold comfortably between typing and tapping.
final class CalibrationModel: ObservableObject {
    enum Phase: Hashable { case idle, still, typing, tapping, done(String), failed(String) }

    @Published var phase: Phase = .idle
    @Published var progress: Double = 0
    @Published var tapsSeen = 0
    @Published var typedText = ""

    private var peaks: [Double] = []
    private var noise = 0.006
    private var typingLevel = 0.01
    private var timer: Timer?
    private var phaseStart = Date()

    static let durations: [Phase: TimeInterval] = [.still: 2.5, .typing: 7, .tapping: 15]

    func start() {
        typedText = ""
        TapEngine.shared.peakSink = { [weak self] amp, _ in self?.peaks.append(amp); self?.peakArrived(amp) }
        begin(.still)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in self?.tick() }
    }

    func cancel() {
        finish()
        phase = .idle
    }

    private func begin(_ p: Phase) {
        phase = p
        peaks.removeAll()
        progress = 0
        tapsSeen = 0
        phaseStart = Date()
    }

    private func tick() {
        guard let total = CalibrationModel.durations[phase] else { return }
        let elapsed = Date().timeIntervalSince(phaseStart)
        progress = min(1, elapsed / total)
        guard elapsed >= total else { return }
        switch phase {
        case .still:
            noise = max(0.004, peaks.max() ?? 0.004)
            begin(.typing)
        case .typing:
            let sorted = peaks.sorted()
            let p95 = sorted.isEmpty ? noise * 2 : sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.95))]
            typingLevel = max(p95, noise * 1.5)
            begin(.tapping)
        case .tapping:
            compute()
        default: break
        }
    }

    private var tapFloor: Double { max(typingLevel * 1.1, noise * 3, 0.01) }

    private func peakArrived(_ amp: Double) {
        guard phase == .tapping, amp > tapFloor else { return }
        tapsSeen = peaks.filter { $0 > tapFloor }.count
        if tapsSeen >= 6 { compute() }
    }

    private func compute() {
        let taps = peaks.filter { $0 > tapFloor }.sorted(by: >)
        guard taps.count >= 2 else {
            finish()
            phase = .failed("We didn't feel enough taps. Try tapping a little more firmly next to the trackpad.")
            return
        }
        let top = Array(taps.prefix(6)).sorted()
        let tapLevel = top[top.count / 2]
        let state = AppState.shared
        var threshold: Double
        var note: String
        if tapLevel > typingLevel * 1.6 {
            threshold = typingLevel + (tapLevel - typingLevel) * 0.38
            note = "Your taps are clearly stronger than typing, so accidental triggers should be rare."
        } else {
            threshold = tapLevel * 0.7
            note = "Your taps were close to typing strength. Tap a little more firmly, or keep “Ignore taps while typing” on."
        }
        threshold = min(max(threshold, 0.012), 0.5)
        state.threshold = threshold
        state.hasCalibrated = true
        finish()
        phase = .done(note)
    }

    private func finish() {
        timer?.invalidate(); timer = nil
        TapEngine.shared.peakSink = nil
    }
}

struct CalibrationPane: View {
    @EnvironmentObject var state: AppState
    @StateObject private var model = CalibrationModel()
    @State private var testing = false
    @State private var recognized: [(Gesture, Date)] = []
    @FocusState private var typingFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PaneHeader(eyebrow: "Calibration", title: "Find your touch.",
                       subtitle: "Tapwise learns the difference between a deliberate tap and everyday typing.")
            LiveGraph(threshold: state.threshold)
                .frame(height: 130)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(nsColor: .controlBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.07)))
            wizard
            SideTeacher()
            sensitivity
            tester
        }
        .onAppear { LiveMeter.shared.isActive = true }
        .onDisappear {
            LiveMeter.shared.isActive = false
            model.cancel()
            stopTesting()
        }
    }

    // MARK: Wizard

    @ViewBuilder private var wizard: some View {
        Card {
            switch model.phase {
            case .idle:
                HStack(spacing: 14) {
                    SymbolTile(symbol: "waveform.path.ecg", color: .pink, size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Guided calibration").font(.system(size: 15, weight: .semibold))
                        Text("Takes about 20 seconds: stay still, type a sentence, then double-tap three times.")
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(state.hasCalibrated ? "Calibrate Again" : "Start") { stopTesting(); model.start() }.buttonStyle(PillButtonStyle())
                }
            case .still:
                stepView(1, "Hold still", "Keep your hands off your Mac for a moment.", progress: model.progress)
            case .typing:
                VStack(alignment: .leading, spacing: 10) {
                    stepView(2, "Type normally", "Type anything in the box below, at your usual speed.", progress: model.progress)
                    TextField("The quick brown fox jumps over the lazy dog", text: $model.typedText)
                        .textFieldStyle(.roundedBorder).focused($typingFocused)
                        .onAppear { typingFocused = true }
                }
            case .tapping:
                VStack(alignment: .leading, spacing: 10) {
                    stepView(3, "Now double-tap", "Tap the palm rest beside the trackpad, twice, then again — three double taps.", progress: model.progress)
                    HStack(spacing: 6) {
                        ForEach(0..<6, id: \.self) { i in
                            Circle().fill(i < model.tapsSeen ? Color.accentColor : Color.primary.opacity(0.1)).frame(width: 12, height: 12)
                        }
                    }
                }
            case .done(let note):
                result(symbol: "checkmark.circle.fill", color: .green, title: "All set", text: note)
            case .failed(let note):
                result(symbol: "exclamationmark.triangle.fill", color: .orange, title: "Let's try that again", text: note)
            }
        }
    }

    private func stepView(_ n: Int, _ title: String, _ text: String, progress: Double) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Step \(n) of 3").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.accentColor)
                Spacer()
                Button("Cancel") { model.cancel() }.buttonStyle(.plain).foregroundStyle(.secondary).font(.system(size: 12))
            }
            Text(title).font(.system(size: 18, weight: .bold))
            Text(text).font(.system(size: 13)).foregroundStyle(.secondary)
            ProgressView(value: progress).progressViewStyle(.linear).tint(.accentColor)
        }
    }

    private func result(symbol: String, color: Color, title: String, text: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 30)).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .semibold))
                Text(text).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button("Done") { model.cancel() }.buttonStyle(PillButtonStyle(prominent: false))
        }
    }

    // MARK: Sensitivity

    private static let firmest = 0.35, lightest = 0.012

    private var sliderValue: Binding<Double> {
        Binding(get: { log(state.threshold / Self.firmest) / log(Self.lightest / Self.firmest) },
                set: { state.threshold = Self.firmest * pow(Self.lightest / Self.firmest, $0) })
    }

    private var sensitivity: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                Text("Fine-tune").font(.system(size: 15, weight: .semibold))
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Tap strength").font(.system(size: 13, weight: .medium))
                        Spacer()
                        Text(String(format: "%.3f g", state.threshold)).font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary)
                    }
                    Slider(value: sliderValue, in: 0...1) {
                        EmptyView()
                    } minimumValueLabel: { Text("Firm").font(.system(size: 11)) } maximumValueLabel: { Text("Light").font(.system(size: 11)) }
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Time between taps").font(.system(size: 13, weight: .medium))
                        Spacer()
                        Text("\(Int(state.tapWindow * 1000)) ms").font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary)
                    }
                    Slider(value: $state.tapWindow, in: 0.25...(state.accessibilityMode ? 1.2 : 0.8)) {
                        EmptyView()
                    } minimumValueLabel: { Text("Quick").font(.system(size: 11)) } maximumValueLabel: { Text("Relaxed").font(.system(size: 11)) }
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Tap and hold sensitivity").font(.system(size: 13, weight: .medium))
                        Text("BETA").font(.system(size: 8, weight: .heavy)).padding(.horizontal, 4).padding(.vertical, 1)
                            .background(Capsule().fill(Color.orange.opacity(0.2))).foregroundStyle(.orange)
                        Spacer()
                        Text(String(format: "%.1f mg", state.holdThreshold * 1000)).font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary)
                    }
                    Slider(value: Binding(get: { 0.02 + 0.002 - state.holdThreshold }, set: { state.holdThreshold = 0.022 - $0 }), in: 0.002...0.02) {
                        EmptyView()
                    } minimumValueLabel: { Text("Firm").font(.system(size: 11)) } maximumValueLabel: { Text("Light").font(.system(size: 11)) }
                }
                HStack {
                    Spacer()
                    Button("Reset to Defaults") {
                        state.threshold = AppState.defaultThreshold
                        state.tapWindow = 0.45
                        state.holdThreshold = 0.004
                    }.buttonStyle(.plain).foregroundStyle(Color.accentColor).font(.system(size: 12, weight: .medium))
                }
            }
        }
    }

    // MARK: Tester

    private var tester: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Try the interaction").font(.system(size: 15, weight: .semibold))
                        Text("Test mode recognizes taps without running any actions.").font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(testing ? "Stop Testing" : "Start Testing") { testing ? stopTesting() : startTesting() }
                        .buttonStyle(PillButtonStyle(prominent: !testing))
                }
                if testing {
                    if recognized.isEmpty {
                        Text("Ready when you are. Try any gesture: single, double, triple, side taps, or tap and hold.")
                            .font(.system(size: 13)).foregroundStyle(.secondary).padding(.vertical, 6)
                    }
                    ForEach(Array(recognized.prefix(4).enumerated()), id: \.offset) { _, item in
                        HStack(spacing: 10) {
                            SymbolTile(symbol: item.0.symbol, color: .accentColor, size: 26)
                            Text(item.0.title).font(.system(size: 13, weight: .semibold))
                            Text("→ " + assignedTitle(item.0)).font(.system(size: 13)).foregroundStyle(.secondary)
                            Spacer()
                            Text(item.1.formatted(date: .omitted, time: .standard)).font(.system(size: 11)).foregroundStyle(.tertiary)
                        }
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
            }
        }
    }

    private func assignedTitle(_ g: Gesture) -> String {
        let c: ActionConfig = state.activeProfile.action(for: g)
        return c.kind == .none ? "not assigned" : c.displayTitle
    }

    private func startTesting() {
        testing = true
        recognized = []
        TapEngine.shared.gestureSink = { g in
            withAnimation(.snappy) { recognized.insert((g, Date()), at: 0) }
            NSSound(named: "Tink")?.play()
        }
        TapEngine.shared.applyConfig()
    }

    private func stopTesting() {
        testing = false
        TapEngine.shared.gestureSink = nil
        TapEngine.shared.applyConfig()
    }
}

/// Scrolling graph of tap energy with the current threshold.
struct LiveGraph: View {
    @ObservedObject private var meter = LiveMeter.shared
    let threshold: Double

    var body: some View {
        Canvas { ctx, size in
            let top = max(threshold * 3, 0.05)
            func y(_ v: Double) -> CGFloat { size.height - CGFloat(min(1, (v / top).squareRoot())) * size.height }
            let n = meter.levels.count
            let barW = size.width / CGFloat(n)
            ctx.fill(Path(CGRect(x: 0, y: size.height - 1, width: size.width, height: 1)), with: .color(.secondary.opacity(0.2)))
            for (i, v) in meter.levels.enumerated() {
                let h = max(2, size.height - y(v))
                let rect = CGRect(x: CGFloat(i) * barW, y: size.height - h, width: max(1, barW - 1), height: h)
                ctx.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(v >= threshold ? .accentColor : .secondary.opacity(0.35)))
            }
            let ty = y(threshold)
            ctx.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: ty)),
                     with: .linearGradient(Gradient(colors: [Color.pink.opacity(0.10), Color.pink.opacity(0.02)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: ty)))
            var line = Path(); line.move(to: CGPoint(x: 0, y: ty)); line.addLine(to: CGPoint(x: size.width, y: ty))
            ctx.stroke(line, with: .color(.pink), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            ctx.draw(Text("Tap threshold").font(.system(size: 10, weight: .semibold)).foregroundColor(.pink),
                     at: CGPoint(x: size.width - 4, y: ty - 8), anchor: .trailing)
        }
        .overlay(alignment: .topLeading) {
            Text("LIVE").font(.system(size: 10, weight: .bold)).foregroundStyle(.secondary).tracking(1)
        }
    }
}

/// Learns how left-side and right-side double taps differ on this Mac.
struct SideTeacher: View {
    @EnvironmentObject var state: AppState
    enum Step { case idle, left, right, done(String), failed(String) }
    @State private var step: Step = .idle
    @State private var leftDirs: [SIMD3<Double>] = []
    @State private var rightDirs: [SIMD3<Double>] = []

    var body: some View {
        Card {
            HStack(spacing: 14) {
                SymbolTile(symbol: "hand.point.left.fill", color: .teal, size: 38)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("Left and right taps").font(.system(size: 15, weight: .semibold))
                        Text("BETA").font(.system(size: 8, weight: .heavy)).padding(.horizontal, 4).padding(.vertical, 1)
                            .background(Capsule().fill(Color.orange.opacity(0.2))).foregroundStyle(.orange)
                    }
                    Text(message).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if case .left = step { dots(leftDirs.count) }
                    if case .right = step { dots(rightDirs.count) }
                }
                Spacer()
                switch step {
                case .left, .right:
                    Button("Cancel") { stop(.idle) }.buttonStyle(PillButtonStyle(prominent: false))
                default:
                    if state.sideModel != nil {
                        Button("Forget") { state.sideModel = nil; step = .idle }.buttonStyle(.plain).foregroundStyle(.secondary).font(.system(size: 12))
                    }
                    Button(state.sideModel == nil ? "Teach" : "Teach Again") { start() }.buttonStyle(PillButtonStyle())
                }
            }
        }
        .onDisappear { if case .left = step { stop(.idle) } else if case .right = step { stop(.idle) } }
    }

    private var message: String {
        switch step {
        case .idle: return state.sideModel == nil
            ? "Teach Tapwise to tell a double tap on the left of the palm rest from one on the right, so each side can do something different."
            : "Learned. Assign actions to “Double tap · left side” and “· right side” in Gestures."
        case .left: return "Double-tap the LEFT side of the palm rest, 3 times."
        case .right: return "Now double-tap the RIGHT side of the palm rest, 3 times."
        case .done(let m), .failed(let m): return m
        }
    }

    private func dots(_ n: Int) -> some View {
        HStack(spacing: 5) { ForEach(0..<3, id: \.self) { i in Circle().fill(i < n ? Color.accentColor : Color.primary.opacity(0.1)).frame(width: 10, height: 10) } }
    }

    private func start() {
        leftDirs = []; rightDirs = []
        step = .left
        TapEngine.shared.sequenceSink = { taps in
            guard taps.count == 2 else { return }
            var avg = taps.map(\.direction).reduce(SIMD3<Double>(0, 0, 0), +) / 2
            avg /= max(1e-9, (avg * avg).sum().squareRoot())
            switch step {
            case .left:
                leftDirs.append(avg)
                if leftDirs.count == 3 { step = .right }
            case .right:
                rightDirs.append(avg)
                if rightDirs.count == 3 { finish() }
            default: break
            }
        }
    }

    private func finish() {
        func mean(_ v: [SIMD3<Double>]) -> SIMD3<Double> {
            let m = v.reduce(SIMD3<Double>(0, 0, 0), +) / Double(v.count)
            return m / max(1e-9, (m * m).sum().squareRoot())
        }
        func spread(_ v: [SIMD3<Double>], _ c: SIMD3<Double>) -> Double {
            v.map { (($0 - c) * ($0 - c)).sum().squareRoot() }.max() ?? 0
        }
        let l = mean(leftDirs), r = mean(rightDirs)
        let sep = ((l - r) * (l - r)).sum().squareRoot()
        let noise = max(spread(leftDirs, l), spread(rightDirs, r))
        if sep > noise * 1.5 && sep > 0.05 {
            state.sideModel = SideModel(left: [l.x, l.y, l.z], right: [r.x, r.y, r.z])
            stop(.done("Learned! Left and right taps look clearly different on this Mac. Assign them in Gestures."))
        } else {
            stop(.failed("Left and right taps felt too similar on this Mac and surface. Try tapping nearer the corners, then teach again."))
        }
    }

    private func stop(_ s: Step) {
        step = s
        TapEngine.shared.sequenceSink = nil
    }
}
