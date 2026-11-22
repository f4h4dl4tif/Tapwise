import AppKit
// Renders the Tapwise icon: a blue gradient squircle with a tapping hand and ripple rings.
let out = CommandLine.arguments[1]
let sizes: [(String, Int)] = [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for (name, px) in sizes {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let inset = s * 0.1
    let body = NSRect(x: inset, y: inset, width: s - 2*inset, height: s - 2*inset)
    let squircle = NSBezierPath(roundedRect: body, xRadius: body.width * 0.225, yRadius: body.width * 0.225)
    NSGradient(colors: [NSColor(calibratedRed: 0.36, green: 0.62, blue: 1.0, alpha: 1),
                        NSColor(calibratedRed: 0.0, green: 0.38, blue: 0.93, alpha: 1)])!.draw(in: squircle, angle: -90)
    NSGraphicsContext.current?.saveGraphicsState()
    squircle.addClip()
    // Ripple rings around the fingertip.
    let tip = NSPoint(x: body.midX - body.width * 0.04, y: body.minY + body.height * 0.66)
    for (i, r) in [0.16, 0.26, 0.36].enumerated() {
        let rr = body.width * CGFloat(r)
        let ring = NSBezierPath(ovalIn: NSRect(x: tip.x - rr, y: tip.y - rr, width: rr*2, height: rr*2))
        ring.lineWidth = max(1, body.width * 0.022)
        NSColor(white: 1, alpha: 0.42 - Double(i) * 0.12).setStroke()
        ring.stroke()
    }
    // Hand symbol.
    let cfg = NSImage.SymbolConfiguration(pointSize: body.width * 0.5, weight: .semibold)
        .applying(.init(paletteColors: [.white]))
    if let hand = NSImage(systemSymbolName: "hand.point.up.fill", accessibilityDescription: nil)?.withSymbolConfiguration(cfg) {
        let hs = hand.size
        let rect = NSRect(x: body.midX - hs.width/2 + body.width*0.03, y: body.minY + body.height*0.1, width: hs.width, height: hs.height)
        hand.draw(in: rect)
    }
    NSGraphicsContext.current?.restoreGraphicsState()
    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/icon_\(name).png"))
}
