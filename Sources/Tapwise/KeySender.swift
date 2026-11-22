import AppKit
import Carbon.HIToolbox

/// Posts synthetic keyboard and media-key events. Requires Accessibility permission.
enum KeySender {
    private static let source = CGEventSource(stateID: .hidSystemState)

    static func press(_ key: Int, _ flags: CGEventFlags = []) {
        let code = CGKeyCode(key)
        let down = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: false)
        down?.flags = flags
        up?.flags = flags
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }

    static func key(_ key: Int, down: Bool, _ flags: CGEventFlags = []) {
        let e = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(key), keyDown: down)
        e?.flags = flags
        e?.post(tap: .cghidEventTap)
    }

    static func press(_ combo: KeyCombo) {
        press(Int(combo.keyCode), cgFlags(from: NSEvent.ModifierFlags(rawValue: combo.modifiers)))
    }

    static func cgFlags(from m: NSEvent.ModifierFlags) -> CGEventFlags {
        var f: CGEventFlags = []
        if m.contains(.command) { f.insert(.maskCommand) }
        if m.contains(.option) { f.insert(.maskAlternate) }
        if m.contains(.control) { f.insert(.maskControl) }
        if m.contains(.shift) { f.insert(.maskShift) }
        if m.contains(.function) { f.insert(.maskSecondaryFn) }
        return f
    }

    // NX_KEYTYPE_* values from IOKit/hidsystem/ev_keymap.h
    enum Media: Int32 {
        case soundUp = 0, soundDown = 1, brightnessUp = 2, brightnessDown = 3, mute = 7
        case play = 16, next = 17, previous = 18, illuminationUp = 21, illuminationDown = 22
    }

    static func media(_ key: Media) {
        func post(down: Bool) {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xA00 : 0xB00)
            let data1 = Int((key.rawValue << 16) | ((down ? 0xA : 0xB) << 8))
            let event = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: flags,
                                           timestamp: 0, windowNumber: 0, context: nil,
                                           subtype: 8, data1: data1, data2: -1)
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
        post(down: true)
        post(down: false)
    }

    /// Presses Control twice, the Dictation shortcut option "Press Control Key Twice".
    static func doublePressControl() {
        for i in 0..<2 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.12) {
                let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_Control), keyDown: true)
                down?.type = .flagsChanged
                down?.flags = .maskControl
                down?.post(tap: .cghidEventTap)
                let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_Control), keyDown: false)
                up?.type = .flagsChanged
                up?.flags = []
                up?.post(tap: .cghidEventTap)
            }
        }
    }

    // MARK: - App switcher (hold ⌘, step with Tab, release after a pause)

    private static var switcherRelease: DispatchWorkItem?

    static func stepAppSwitcher() {
        if switcherRelease == nil {
            key(kVK_Command, down: true, .maskCommand)
        }
        press(kVK_Tab, .maskCommand)
        switcherRelease?.cancel()
        let release = DispatchWorkItem {
            key(kVK_Command, down: false)
            switcherRelease = nil
        }
        switcherRelease = release
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4, execute: release)
    }

    static func switchToPreviousApp() {
        key(kVK_Command, down: true, .maskCommand)
        press(kVK_Tab, .maskCommand)
        key(kVK_Command, down: false)
    }

    // MARK: - Display names for recorded shortcuts

    static func displayString(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, characters: String?) -> String {
        var s = ""
        if modifiers.contains(.control) { s += "⌃" }
        if modifiers.contains(.option) { s += "⌥" }
        if modifiers.contains(.shift) { s += "⇧" }
        if modifiers.contains(.command) { s += "⌘" }
        let special: [Int: String] = [
            kVK_Return: "↩", kVK_Tab: "⇥", kVK_Space: "Space", kVK_Delete: "⌫", kVK_Escape: "⎋",
            kVK_ForwardDelete: "⌦", kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
            kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
            kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
            kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        ]
        if let name = special[Int(keyCode)] { return s + name }
        return s + (characters?.uppercased() ?? "?")
    }
}
