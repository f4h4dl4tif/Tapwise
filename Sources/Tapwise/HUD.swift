import AppKit
import SwiftUI

/// A small rounded confirmation that floats above everything, like the system volume indicator.
final class HUD {
    static let shared = HUD()
    private var panel: NSPanel?
    private var hideWork: DispatchWorkItem?

    func show(symbol: String, text: String, caption: String, large: Bool = false) {
        let view = HUDView(symbol: symbol, text: text, caption: caption).scaleEffect(large ? 1.6 : 1).padding(large ? 40 : 0)
        let hosting = NSHostingView(rootView: view)
        hosting.layoutSubtreeIfNeeded()
        let size = hosting.fittingSize

        let panel = self.panel ?? makePanel()
        self.panel = panel
        panel.contentView = hosting
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            panel.setFrame(NSRect(x: f.midX - size.width / 2, y: f.minY + f.height * 0.16, width: size.width, height: size.height), display: true)
        }
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.15; panel.animator().alphaValue = 1 }

        hideWork?.cancel()
        let work = DispatchWorkItem { [weak panel] in
            guard let panel else { return }
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.35; panel.animator().alphaValue = 0 }) { panel.orderOut(nil) }
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (large ? 3.2 : 1.6), execute: work)
    }

    private func makePanel() -> NSPanel {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        return p
    }
}

private struct HUDView: View {
    let symbol: String
    let text: String
    let caption: String

    @State private var appeared = false

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Color.accentColor.gradient).frame(width: 34, height: 34)
                    .shadow(color: Color.accentColor.opacity(0.45), radius: appeared ? 6 : 0)
                Image(systemName: symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(caption.uppercased()).font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary).tracking(0.6)
                Text(text).font(.system(size: 14, weight: .semibold)).lineLimit(1)
            }
        }
        .padding(.leading, 10).padding(.trailing, 20).padding(.vertical, 9)
        .modifier(HUDBackground(glass: AppState.shared.useGlass))
        .scaleEffect(appeared ? 1 : 0.82)
        .offset(y: appeared ? 0 : 8)
        .onAppear { withAnimation(.spring(response: 0.32, dampingFraction: 0.68)) { appeared = true } }
        .padding(20)
        .fixedSize()
    }
}

/// Material capsule, or a Liquid Glass capsule with the glass theme on.
private struct HUDBackground: ViewModifier {
    let glass: Bool
    func body(content: Content) -> some View {
        if glass {
            content.glassSurface(true, in: Capsule())
        } else {
            content
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.18)))
                .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
        }
    }
}
