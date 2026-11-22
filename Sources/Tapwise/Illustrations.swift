import SwiftUI

/// A MacBook drawn in SwiftUI with ripples on the palm rest, double-tapping on a loop.
struct MacBookTapIllustration: View {
    var animate = true

    var body: some View {
        TimelineView(.animation(paused: !animate)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in draw(&ctx, size: size, time: animate ? t : 0.35) }
        }
        .aspectRatio(1.62, contentMode: .fit)
        .accessibilityLabel("A MacBook being double-tapped on the palm rest")
    }

    private func draw(_ ctx: inout GraphicsContext, size: CGSize, time: TimeInterval) {
        let w = size.width, h = size.height
        // Lid
        let lid = CGRect(x: w * 0.14, y: h * 0.04, width: w * 0.72, height: h * 0.66)
        let lidPath = Path(roundedRect: lid, cornerRadius: w * 0.022, style: .continuous)
        ctx.fill(lidPath, with: .color(Color(white: 0.12)))
        let screen = lid.insetBy(dx: w * 0.012, dy: w * 0.012)
        let screenPath = Path(roundedRect: screen, cornerRadius: w * 0.012, style: .continuous)
        ctx.fill(screenPath, with: .linearGradient(Gradient(colors: [Color(red: 0.62, green: 0.78, blue: 1.0), Color(red: 0.18, green: 0.42, blue: 0.95)]),
                                                   startPoint: CGPoint(x: screen.minX, y: screen.minY), endPoint: CGPoint(x: screen.maxX, y: screen.maxY)))
        // Soft wave shapes on the wallpaper.
        ctx.drawLayer { layer in
            layer.clip(to: screenPath)
            for i in 0..<3 {
                var wave = Path()
                let baseY = screen.minY + screen.height * (0.45 + Double(i) * 0.14)
                wave.move(to: CGPoint(x: screen.minX, y: baseY))
                wave.addCurve(to: CGPoint(x: screen.maxX, y: baseY - screen.height * 0.18),
                              control1: CGPoint(x: screen.minX + screen.width * 0.35, y: baseY - screen.height * 0.35),
                              control2: CGPoint(x: screen.minX + screen.width * 0.6, y: baseY + screen.height * 0.25))
                wave.addLine(to: CGPoint(x: screen.maxX, y: screen.maxY))
                wave.addLine(to: CGPoint(x: screen.minX, y: screen.maxY))
                wave.closeSubpath()
                layer.fill(wave, with: .color(.white.opacity(0.13 + Double(i) * 0.05)))
            }
        }
        // Notch
        let notch = CGRect(x: lid.midX - w * 0.045, y: screen.minY, width: w * 0.09, height: h * 0.025)
        ctx.fill(Path(roundedRect: notch, cornerRadius: h * 0.01), with: .color(Color(white: 0.12)))

        // Base (deck) in perspective
        let deckTop = lid.maxY + h * 0.005
        var deck = Path()
        deck.move(to: CGPoint(x: w * 0.12, y: deckTop))
        deck.addLine(to: CGPoint(x: w * 0.88, y: deckTop))
        deck.addLine(to: CGPoint(x: w * 0.99, y: h * 0.93))
        deck.addLine(to: CGPoint(x: w * 0.01, y: h * 0.93))
        deck.closeSubpath()
        ctx.fill(deck, with: .linearGradient(Gradient(colors: [Color(white: 0.86), Color(white: 0.74)]),
                                             startPoint: CGPoint(x: 0, y: deckTop), endPoint: CGPoint(x: 0, y: h * 0.93)))
        let front = CGRect(x: w * 0.01, y: h * 0.93, width: w * 0.98, height: h * 0.03)
        ctx.fill(Path(roundedRect: front, cornerRadius: h * 0.015), with: .color(Color(white: 0.62)))
        // Keyboard area
        var keys = Path()
        keys.move(to: CGPoint(x: w * 0.2, y: deckTop + h * 0.03))
        keys.addLine(to: CGPoint(x: w * 0.8, y: deckTop + h * 0.03))
        keys.addLine(to: CGPoint(x: w * 0.83, y: deckTop + h * 0.11))
        keys.addLine(to: CGPoint(x: w * 0.17, y: deckTop + h * 0.11))
        keys.closeSubpath()
        ctx.fill(keys, with: .color(Color(white: 0.3).opacity(0.75)))
        // Trackpad
        var pad = Path()
        pad.move(to: CGPoint(x: w * 0.38, y: deckTop + h * 0.13))
        pad.addLine(to: CGPoint(x: w * 0.62, y: deckTop + h * 0.13))
        pad.addLine(to: CGPoint(x: w * 0.635, y: h * 0.91))
        pad.addLine(to: CGPoint(x: w * 0.365, y: h * 0.91))
        pad.closeSubpath()
        ctx.fill(pad, with: .color(Color(white: 0.8)))
        ctx.stroke(pad, with: .color(Color(white: 0.68)), lineWidth: 0.6)

        // Double tap on the right palm rest: two ripples per 2.6 s loop.
        let spot = CGPoint(x: w * 0.76, y: deckTop + h * 0.17)
        let cycle = time.truncatingRemainder(dividingBy: 2.6)
        for start in [0.0, 0.28] {
            let p = (cycle - start) / 1.1
            guard p >= 0 && p <= 1 else { continue }
            let r = w * (0.02 + 0.09 * p)
            let ellipse = CGRect(x: spot.x - r, y: spot.y - r * 0.42, width: r * 2, height: r * 0.84)
            ctx.stroke(Path(ellipseIn: ellipse), with: .color(Color.accentColor.opacity(0.85 * (1 - p))), lineWidth: max(1, w * 0.006))
        }
        // Fingertip
        let press = cycle < 0.08 || (cycle > 0.28 && cycle < 0.36)
        let tipR = w * (press ? 0.017 : 0.02)
        let tip = CGRect(x: spot.x - tipR, y: spot.y - tipR * 0.7 - (press ? 0 : h * 0.012), width: tipR * 2, height: tipR * 1.4)
        ctx.fill(Path(ellipseIn: tip), with: .color(Color.accentColor.opacity(press ? 0.95 : 0.6)))
    }
}

/// Dots that show how a gesture is tapped.
struct RhythmGlyph: View {
    let gesture: Gesture
    var knock: KnockPattern?
    var color: Color = .accentColor
    var dot: CGFloat = 6

    var body: some View {
        HStack(spacing: 0) {
            switch gesture {
            case .singleTap: dots([])
            case .doubleTap: dots([0.18])
            case .tripleTap: dots([0.18, 0.18])
            case .leftDoubleTap:
                Image(systemName: "arrowtriangle.left.fill").font(.system(size: dot * 0.9)).foregroundStyle(color.opacity(0.6)).padding(.trailing, 3)
                dots([0.18])
            case .rightDoubleTap:
                dots([0.18])
                Image(systemName: "arrowtriangle.right.fill").font(.system(size: dot * 0.9)).foregroundStyle(color.opacity(0.6)).padding(.leading, 3)
            case .tapAndHold:
                Circle().fill(color).frame(width: dot, height: dot)
                Capsule().fill(color.opacity(0.45)).frame(width: dot * 3.2, height: dot * 0.55)
            case .knock: dots(knock?.intervals ?? [0.2, 0.4, 0.2])
            }
        }
        .accessibilityHidden(true)
    }

    private func dots(_ gaps: [Double]) -> some View {
        return HStack(spacing: 0) {
            Circle().fill(color).frame(width: dot, height: dot)
            ForEach(Array(gaps.enumerated()), id: \.offset) { _, g in
                Color.clear.frame(width: dot * CGFloat(0.6 + 1.6 * min(g, 0.8) / 0.36), height: dot)
                Circle().fill(color).frame(width: dot, height: dot)
            }
        }
    }
}
