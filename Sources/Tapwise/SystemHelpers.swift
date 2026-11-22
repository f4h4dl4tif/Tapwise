import AppKit
import CoreWLAN
import IOKit.ps

enum SystemHelpers {
    // MARK: Shell helpers

    @discardableResult
    static func run(_ path: String, _ args: [String], wait: Bool = false) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return nil }
        guard wait else { return "" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func appleScript(_ source: String) -> NSAppleEventDescriptor? {
        var error: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error { NSLog("Tapwise AppleScript error: \(error)") }
        return result
    }

    // MARK: Microphone

    private static var savedInputVolume = 75

    /// Returns true when the microphone is now muted.
    static func toggleMicrophone() -> Bool {
        let current = appleScript("input volume of (get volume settings)")?.int32Value ?? 0
        if current > 0 {
            savedInputVolume = Int(current)
            appleScript("set volume input volume 0")
            return true
        } else {
            appleScript("set volume input volume \(max(savedInputVolume, 10))")
            return false
        }
    }

    // MARK: Wi-Fi

    /// Returns the new power state, or nil when there's no Wi-Fi interface.
    static func toggleWiFi() -> Bool? {
        guard let iface = CWWiFiClient.shared().interface() else { return nil }
        let newState = !iface.powerOn()
        do { try iface.setPower(newState) } catch { return nil }
        return newState
    }

    // MARK: Bluetooth (IOBluetooth preference functions, loaded at runtime)

    private typealias GetPower = @convention(c) () -> Int32
    private typealias SetPower = @convention(c) (Int32) -> Void
    private static let bluetooth = dlopen("/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth", RTLD_LAZY)

    static func toggleBluetooth() -> Bool? {
        guard let bluetooth,
              let g = dlsym(bluetooth, "IOBluetoothPreferenceGetControllerPowerState"),
              let s = dlsym(bluetooth, "IOBluetoothPreferenceSetControllerPowerState") else { return nil }
        let get = unsafeBitCast(g, to: GetPower.self)
        let set = unsafeBitCast(s, to: SetPower.self)
        let newState: Int32 = get() == 0 ? 1 : 0
        set(newState)
        return newState == 1
    }

    // MARK: Disks

    /// Ejects every external, removable, or network volume. Returns how many were ejected.
    static func ejectExternalDisks() -> Int {
        let keys: [URLResourceKey] = [.volumeIsInternalKey, .volumeIsEjectableKey, .volumeIsRemovableKey, .volumeIsLocalKey, .volumeIsRootFileSystemKey]
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        var count = 0
        for url in volumes {
            guard let v = try? url.resourceValues(forKeys: Set(keys)) else { continue }
            if v.volumeIsRootFileSystem == true { continue }
            let external = v.volumeIsInternal == false || v.volumeIsEjectable == true || v.volumeIsRemovable == true || v.volumeIsLocal == false
            guard external, url.path.hasPrefix("/Volumes/") else { continue }
            if (try? NSWorkspace.shared.unmountAndEjectDevice(at: url)) != nil { count += 1 }
        }
        return count
    }

    // MARK: Battery

    static func batteryDescription() -> (symbol: String, text: String) {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else {
            return ("bolt.fill", "Power adapter")
        }
        for ps in list {
            guard let d = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any],
                  (d[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType else { continue }
            let cur = d[kIOPSCurrentCapacityKey] as? Int ?? 0
            let maxCap = d[kIOPSMaxCapacityKey] as? Int ?? 100
            let pct = maxCap > 0 ? Int((Double(cur) / Double(maxCap) * 100).rounded()) : cur
            let charging = d[kIOPSIsChargingKey] as? Bool ?? false
            let onAC = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
            var text = "\(pct)%"
            if charging {
                if let t = d[kIOPSTimeToFullChargeKey] as? Int, t > 0 { text += " · full in \(format(minutes: t))" } else { text += " · charging" }
            } else if onAC {
                text += " · on power"
            } else if let t = d[kIOPSTimeToEmptyKey] as? Int, t > 0 {
                text += " · \(format(minutes: t)) left"
            }
            let symbol = charging ? "battery.100percent.bolt" :
                pct > 87 ? "battery.100percent" : pct > 62 ? "battery.75percent" :
                pct > 37 ? "battery.50percent" : pct > 12 ? "battery.25percent" : "battery.0percent"
            return (symbol, text)
        }
        return ("bolt.fill", "Power adapter")
    }

    private static func format(minutes: Int) -> String {
        minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
    }

    // MARK: Weather (wttr.in — location comes from your IP unless you set a city)

    static func fetchWeather(city: String, completion: @escaping (String?) -> Void) {
        let place = city.trimmingCharacters(in: .whitespaces).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? ""
        let units = Locale.current.measurementSystem == .us ? "u" : "m"
        guard let url = URL(string: "https://wttr.in/\(place)?format=%c%t+%C+·+%l&\(units)") else { completion(nil); return }
        var req = URLRequest(url: url, timeoutInterval: 8)
        req.setValue("curl/8", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { data, resp, _ in
            let text = data.flatMap { String(data: $0, encoding: .utf8) }?.trimmingCharacters(in: .whitespacesAndNewlines)
            let ok = (resp as? HTTPURLResponse)?.statusCode == 200 && !(text ?? "").isEmpty && !(text ?? "").contains("<")
            DispatchQueue.main.async { completion(ok ? text : nil) }
        }.resume()
    }

    // MARK: Shortcuts

    static func shortcutNames() -> [String] {
        (run("/usr/bin/shortcuts", ["list"], wait: true) ?? "")
            .split(separator: "\n").map { String($0) }.filter { !$0.isEmpty }.sorted()
    }

    static func runShortcut(_ name: String) {
        run("/usr/bin/shortcuts", ["run", name])
    }
}
