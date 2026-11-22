import AppKit
import ApplicationServices

/// Moves and resizes the front window through the Accessibility API.
enum WindowManager {
    enum Placement { case leftHalf, rightHalf, maximize }

    private static func focusedWindow() -> AXUIElement? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, kAXFocusedWindowAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private static func frame(of window: AXUIElement) -> CGRect? {
        var posValue: CFTypeRef?, sizeValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &posValue) == .success,
              AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeValue) == .success else { return nil }
        var pos = CGPoint.zero, size = CGSize.zero
        AXValueGetValue(posValue as! AXValue, .cgPoint, &pos)
        AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
        return CGRect(origin: pos, size: size)
    }

    private static func setFrame(_ rect: CGRect, of window: AXUIElement) {
        var pos = rect.origin, size = rect.size
        if let p = AXValueCreate(.cgPoint, &pos) { AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, p) }
        if let s = AXValueCreate(.cgSize, &size) { AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, s) }
        // Apps that clamp size on move need a second pass.
        if let p = AXValueCreate(.cgPoint, &pos) { AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, p) }
    }

    /// Accessibility coordinates have their origin at the top-left of the primary screen.
    private static func visibleFrameInAXSpace(containing axRect: CGRect) -> CGRect {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let cocoaCenter = CGPoint(x: axRect.midX, y: primaryHeight - axRect.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(cocoaCenter) } ?? NSScreen.main ?? NSScreen.screens[0]
        let vf = screen.visibleFrame
        return CGRect(x: vf.minX, y: primaryHeight - vf.maxY, width: vf.width, height: vf.height)
    }

    @discardableResult
    static func place(_ placement: Placement) -> Bool {
        guard let window = focusedWindow(), let current = frame(of: window) else { return false }
        let area = visibleFrameInAXSpace(containing: current)
        let target: CGRect
        switch placement {
        case .leftHalf: target = CGRect(x: area.minX, y: area.minY, width: area.width / 2, height: area.height)
        case .rightHalf: target = CGRect(x: area.midX, y: area.minY, width: area.width / 2, height: area.height)
        case .maximize: target = area
        }
        setFrame(target, of: window)
        return true
    }

    @discardableResult
    static func toggleFullScreen() -> Bool {
        guard let window = focusedWindow() else { return false }
        var value: CFTypeRef?
        let attr = "AXFullScreen" as CFString
        if AXUIElementCopyAttributeValue(window, attr, &value) == .success, let isFull = value as? Bool {
            return AXUIElementSetAttributeValue(window, attr, (!isFull) as CFBoolean) == .success
        }
        return false
    }
}
