import AppKit
import SwiftUI

// MARK: - Result panel (Apple Intelligence output)

final class ResultPanel: NSObject, ObservableObject, NSWindowDelegate {
    @Published var title: String
    @Published var symbol: String
    @Published var text: String?
    @Published var error: String?
    @Published var canReplace = false
    private var panel: NSPanel?
    private static var current: ResultPanel?

    init(title: String, symbol: String) { self.title = title; self.symbol = symbol }

    @discardableResult
    static func show(title: String, symbol: String) -> ResultPanel {
        current?.close()
        let model = ResultPanel(title: title, symbol: symbol)
        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 440, height: 300),
                        styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel, .utilityWindow],
                        backing: .buffered, defer: false)
        p.titlebarAppearsTransparent = true
        p.titleVisibility = .hidden
        p.isFloatingPanel = true
        p.level = .floating
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.contentView = NSHostingView(rootView: ResultView(model: model))
        p.delegate = model
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            p.setFrameOrigin(NSPoint(x: f.maxX - 460, y: f.maxY - 320))
        }
        p.orderFrontRegardless()
        model.panel = p
        current = model
        return model
    }

    func finish(_ result: String) { text = result.trimmingCharacters(in: .whitespacesAndNewlines) }
    func fail(_ message: String) { error = message }
    func close() { panel?.close() }
    func windowWillClose(_ notification: Notification) { if ResultPanel.current === self { ResultPanel.current = nil } }
}

private struct ResultView: View {
    @ObservedObject var model: ResultPanel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                SymbolTile(symbol: model.symbol, color: .purple, size: 28)
                Text(model.title).font(.system(size: 15, weight: .bold))
                Spacer()
                Text("Apple Intelligence").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
            }
            Group {
                if let error = model.error {
                    Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        .font(.system(size: 13)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else if let text = model.text {
                    ScrollView { Text(text).font(.system(size: 13)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
                } else {
                    VStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text("Thinking…").font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            HStack {
                Spacer()
                if let text = model.text {
                    if model.canReplace {
                        Button("Replace Selection") { Selection.replace(with: text); model.close() }.buttonStyle(PillButtonStyle(prominent: false))
                    }
                    Button("Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text, forType: .string)
                        model.close()
                    }.buttonStyle(PillButtonStyle())
                } else {
                    Button("Close") { model.close() }.buttonStyle(PillButtonStyle(prominent: false))
                }
            }
        }
        .padding(18)
        .padding(.top, 8)
        .frame(minWidth: 380, minHeight: 220)
    }
}

// MARK: - One-hand scan menu

/// A menu that steps through actions on its own; a single tap runs the highlighted one,
/// a double tap closes it. Designed for one-handed or limited-mobility use.
final class ScanMenu: ObservableObject {
    static let shared = ScanMenu()
    @Published var index = 0
    @Published var items: [ActionConfig] = []
    private var panel: NSPanel?
    private var timer: Timer?
    private var steps = 0
    var isOpen: Bool { panel?.isVisible == true }

    func open() {
        let s = AppState.shared
        items = s.scanItems.filter { $0.kind != .none && $0.kind != .scanMenu }
        guard !items.isEmpty else { return }
        index = 0
        steps = 0
        let p = panel ?? makePanel()
        panel = p
        let host = NSHostingView(rootView: ScanMenuView(menu: self))
        p.contentView = host
        let size = host.fittingSize
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            p.setFrame(NSRect(x: f.midX - size.width / 2, y: f.midY - size.height / 2, width: size.width, height: size.height), display: true)
        }
        p.orderFrontRegardless()
        if s.speakActions { Speech.say(items[0].displayTitle) }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: max(0.6, s.scanInterval), repeats: true) { [weak self] _ in self?.advance() }
    }

    private func advance() {
        steps += 1
        if steps >= items.count * 3 { close(); return }      // three passes with no choice
        index = (index + 1) % items.count
        if AppState.shared.speakActions { Speech.say(items[index].displayTitle) }
    }

    func select() {
        guard isOpen, items.indices.contains(index) else { return }
        let config = items[index]
        close()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { TapEngine.shared.run(config, gesture: nil) }
    }

    func close() {
        timer?.invalidate(); timer = nil
        panel?.orderOut(nil)
    }

    private func makePanel() -> NSPanel {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        return p
    }
}

private struct ScanMenuView: View {
    @ObservedObject var menu: ScanMenu

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Tap once to choose · double-tap to close").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                .padding(.bottom, 4)
            ForEach(Array(menu.items.enumerated()), id: \.offset) { i, item in
                let on = i == menu.index
                HStack(spacing: 14) {
                    SymbolTile(symbol: item.kind.symbol, color: on ? .white.opacity(0.25) : item.kind.color, size: 40)
                    Text(item.displayTitle).font(.system(size: 22, weight: .semibold))
                    Spacer()
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .foregroundStyle(on ? Color.white : .primary)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(on ? Color.accentColor : Color.clear))
                .animation(.snappy(duration: 0.2), value: menu.index)
            }
        }
        .padding(20)
        .frame(width: 440)
        .modifier(ScanBackground(glass: AppState.shared.useGlass))
        .padding(10)
    }
}

/// Material card, or Liquid Glass with the glass theme on.
private struct ScanBackground: ViewModifier {
    let glass: Bool
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        if glass {
            content.glassSurface(true, in: shape)
        } else {
            content
                .background(shape.fill(.regularMaterial))
                .overlay(shape.strokeBorder(.white.opacity(0.15)))
        }
    }
}
