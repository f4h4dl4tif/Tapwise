import AppKit
import CoreAudio

/// Decides when a recognized gesture should be held back: during calls, presentations, or
/// full-screen apps (typing is handled by the engine).
enum SmartPause {
    static let presentationApps: Set<String> = ["com.apple.iWork.Keynote", "com.microsoft.Powerpoint", "com.apple.Keynote"]

    /// A short reason when the action should not run, otherwise nil.
    static func reason(for config: ActionConfig) -> String? {
        let s = AppState.shared
        if s.pauseDuringCalls && microphoneInUse() && config.kind != .toggleMicrophone {
            return "Paused during a call"
        }
        let presenting = isPresenting()
        if s.pauseWhilePresenting && presenting && config.kind.category != .presenter {
            return "Paused while presenting"
        }
        if s.pauseInFullScreen && !presenting && frontmostIsFullScreen() {
            return "Paused in a full-screen app"
        }
        return nil
    }

    static func isPresenting() -> Bool {
        guard let id = NSWorkspace.shared.frontmostApplication?.bundleIdentifier, presentationApps.contains(id) else { return false }
        return frontmostIsFullScreen()
    }

    /// True when the default input device is being used by any app (a call or recording).
    static func microphoneInUse() -> Bool {
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &device) == noErr, device != 0 else { return false }
        var running: UInt32 = 0
        size = UInt32(MemoryLayout<UInt32>.size)
        addr.mSelector = kAudioDevicePropertyDeviceIsRunningSomewhere
        guard AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &running) == noErr else { return false }
        return running != 0
    }

    /// True when the front app has a window covering a whole screen.
    static func frontmostIsFullScreen() -> Bool {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return false }
        let screens = NSScreen.screens.map(\.frame.size)
        for w in list where (w[kCGWindowOwnerPID as String] as? pid_t) == pid && (w[kCGWindowLayer as String] as? Int) == 0 {
            guard let b = w[kCGWindowBounds as String] as? [String: CGFloat] else { continue }
            let size = CGSize(width: b["Width"] ?? 0, height: b["Height"] ?? 0)
            if screens.contains(where: { abs($0.width - size.width) < 2 && abs($0.height - size.height) < 2 }) { return true }
        }
        return false
    }
}
