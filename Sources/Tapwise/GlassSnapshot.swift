#if DEBUG
// Developer aid: `Tapwise --glass-snapshot <dir>` captures Settings panes, the menu-bar panel and the
// floating panels with the Liquid Glass theme off and on, in light and dark, from the real on-screen
// windows (cacheDisplay can't draw glass). Saved settings are restored before quitting.

import AppKit
import SwiftUI

enum GlassSnapshot {
    typealias CapFn = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?

    /// `below` also includes this app's windows underneath (the backdrop). Crops to the window frame plus `margin`.
    static func capture(_ w: NSWindow, below: Bool = false, margin: CGFloat = 0, to url: URL) {
        let f = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage"), to: CapFn.self)
        let primaryH = NSScreen.screens.first?.frame.height ?? 0
        let r = w.frame.insetBy(dx: -margin, dy: -margin)
        let rect = CGRect(x: r.minX, y: primaryH - r.maxY, width: r.width, height: r.height)
        guard let img = f(rect, below ? (4 | 8) : (1 | 8), UInt32(w.windowNumber), 1 | 8)?.takeRetainedValue(),
              let png = NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:]) else {
            print("capture failed \(url.lastPathComponent)"); return
        }
        try? png.write(to: url)
        print("wrote \(url.lastPathComponent)")
    }

    static func run(dir: String, delegate: AppDelegate) {
        let out = URL(fileURLWithPath: dir)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let s = AppState.shared
        let d = UserDefaults.standard
        let keys = ["glassTheme", "speakActions", "lastPane"]
        let saved = Dictionary(uniqueKeysWithValues: keys.map { ($0, d.object(forKey: $0)) })
        let origGlass = s.glassTheme, origSpeak = s.speakActions, origPane = delegate.navigation.pane
        s.speakActions = false

        var steps: [() -> Void] = []
        var backdrop: NSWindow?
        var menuWindow: NSWindow?
        let panes: [SettingsPane] = [.welcome, .general, .gestures, .accessibility]
        for dark in [false, true] {
            for glass in [false, true] {
                let suffix = "\(glass ? "glass" : "plain")-\(dark ? "dark" : "light")"
                steps.append {
                    NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                    s.glassTheme = glass
                }
                for pane in panes {
                    steps.append { delegate.openSettings(pane) }
                    steps.append {
                        if let w = delegate.settingsWindowForSnapshot { capture(w, to: out.appendingPathComponent("settings-\(pane.rawValue)-\(suffix).png")) }
                    }
                }
                steps.append {
                    delegate.settingsWindowForSnapshot?.orderOut(nil)
                    let screen = NSScreen.main!
                    let b = NSWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
                    b.level = .floating
                    b.contentView = NSHostingView(rootView: Backdrop(dark: dark))
                    b.setFrame(screen.frame, display: true)
                    b.orderFrontRegardless()
                    backdrop = b
                    // The menu-bar panel, hosted like MenuBarExtra's window.
                    let host = NSHostingView(rootView: MenuBarView().environmentObject(s))
                    host.frame = NSRect(origin: .zero, size: host.fittingSize)
                    let m = NSPanel(contentRect: host.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
                    m.level = .statusBar
                    m.isOpaque = false
                    m.backgroundColor = .clear
                    let fx = NSVisualEffectView(frame: host.frame)
                    fx.material = .menu; fx.state = .active; fx.wantsLayer = true; fx.layer?.cornerRadius = 12
                    fx.addSubview(host)
                    m.contentView = fx
                    m.setFrameOrigin(NSPoint(x: screen.frame.maxX - host.frame.width - 80, y: screen.visibleFrame.maxY - host.frame.height - 10))
                    m.orderFrontRegardless()
                    menuWindow = m
                    HUD.shared.show(symbol: "camera.viewfinder", text: "Screenshot to clipboard", caption: "Double tap")
                    ScanMenu.shared.open()
                }
                steps.append {
                    if let m = menuWindow { capture(m, below: true, margin: 20, to: out.appendingPathComponent("menubar-\(suffix).png")) }
                    for w in NSApp.windows where w.isVisible && w is NSPanel && w !== menuWindow {
                        let name = w.frame.width > 300 ? "scanmenu" : "hud"
                        capture(w, below: true, margin: 20, to: out.appendingPathComponent("\(name)-\(suffix).png"))
                    }
                    ScanMenu.shared.close()
                    menuWindow?.orderOut(nil)
                    backdrop?.orderOut(nil)
                }
            }
        }
        steps.append {
            s.glassTheme = origGlass; s.speakActions = origSpeak; delegate.navigation.pane = origPane
            for (k, v) in saved { if let v { d.set(v, forKey: k) } else { d.removeObject(forKey: k) } }
            d.synchronize()
            exit(0)
        }
        for (n, step) in steps.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5 + Double(n) * 1.0, execute: step)
        }
    }

    private struct Backdrop: View {
        let dark: Bool
        var body: some View {
            ZStack {
                (dark ? Color(white: 0.11) : Color(white: 0.96))
                GeometryReader { g in
                    ForEach(0..<24, id: \.self) { i in
                        Circle().fill([Color.blue, .orange, .green, .pink, .purple, .yellow][i % 6].opacity(dark ? 0.55 : 0.7))
                            .frame(width: 260, height: 260)
                            .position(x: CGFloat((i * 397) % Int(max(g.size.width, 1))), y: CGFloat((i * 241) % Int(max(g.size.height, 1))))
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(0..<60, id: \.self) { i in
                        Text(String(repeating: "The quick brown fox jumps over the lazy dog \(i). ", count: 6))
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(dark ? .white.opacity(0.85) : .black.opacity(0.85))
                            .lineLimit(1).fixedSize()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .clipped()
            }
        }
    }
}
#endif
