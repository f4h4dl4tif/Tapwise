import Foundation
import IOKit
import IOKit.hid

/// Reads the built-in accelerometer that Apple silicon MacBooks expose through the
/// Sensor Processing Unit (`AppleSPUHIDDevice`, vendor usage page 0xFF00, usage 3).
/// Samples arrive on a dedicated thread at roughly 800 Hz, in units of g.
final class MotionSensor {
    typealias Handler = (_ x: Double, _ y: Double, _ z: Double, _ time: TimeInterval) -> Void

    private let handler: Handler
    private var thread: Thread?
    private var runLoop: CFRunLoop?
    private var device: IOHIDDevice?
    private let reportBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
    private(set) var isRunning = false

    init(handler: @escaping Handler) { self.handler = handler }

    deinit { stop(); reportBuffer.deallocate() }

    /// True when this Mac has the sensor at all (desktop Macs and Intel Macs do not).
    static var isAvailable: Bool { findAccelService() != 0 }

    @discardableResult
    func start() -> Bool {
        guard !isRunning else { return true }
        guard MotionSensor.isAvailable else { return false }
        isRunning = true
        let t = Thread { [weak self] in self?.threadMain() }
        t.name = "Tapwise.MotionSensor"
        t.qualityOfService = .userInteractive
        thread = t
        t.start()
        return true
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        if let rl = runLoop { CFRunLoopStop(rl) }
        thread = nil
    }

    /// Re-applies the driver wake-up properties; needed after the Mac sleeps.
    func restart() { stop(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.start() } }

    // MARK: - Private

    private static func findAccelService() -> io_service_t {
        var iter: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleSPUHIDDevice"), &iter) == KERN_SUCCESS else { return 0 }
        defer { IOObjectRelease(iter) }
        while case let service = IOIteratorNext(iter), service != 0 {
            let page = IORegistryEntryCreateCFProperty(service, "PrimaryUsagePage" as CFString, nil, 0)?.takeRetainedValue() as? Int
            let usage = IORegistryEntryCreateCFProperty(service, "PrimaryUsage" as CFString, nil, 0)?.takeRetainedValue() as? Int
            if page == 0xFF00 && usage == 3 { return service }
            IOObjectRelease(service)
        }
        return 0
    }

    private static func wakeDrivers() {
        var iter: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleSPUHIDDriver"), &iter) == KERN_SUCCESS else { return }
        defer { IOObjectRelease(iter) }
        while case let service = IOIteratorNext(iter), service != 0 {
            IORegistryEntrySetCFProperty(service, "SensorPropertyReportingState" as CFString, 1 as CFNumber)
            IORegistryEntrySetCFProperty(service, "SensorPropertyPowerState" as CFString, 1 as CFNumber)
            IORegistryEntrySetCFProperty(service, "ReportInterval" as CFString, 1000 as CFNumber) // µs
            IOObjectRelease(service)
        }
    }

    private func threadMain() {
        MotionSensor.wakeDrivers()
        let service = MotionSensor.findAccelService()
        guard service != 0, let dev = IOHIDDeviceCreate(kCFAllocatorDefault, service) else {
            if service != 0 { IOObjectRelease(service) }
            isRunning = false
            return
        }
        IOObjectRelease(service)
        guard IOHIDDeviceOpen(dev, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else { isRunning = false; return }
        device = dev
        runLoop = CFRunLoopGetCurrent()

        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(dev, reportBuffer, 64, { context, _, _, _, _, report, length in
            guard let context, length >= 18 else { return }
            let sensor = Unmanaged<MotionSensor>.fromOpaque(context).takeUnretainedValue()
            func axis(_ offset: Int) -> Double {
                var raw: Int32 = 0
                memcpy(&raw, report.advanced(by: offset), 4)
                return Double(Int32(littleEndian: raw)) / 65536.0
            }
            sensor.handler(axis(6), axis(10), axis(14), ProcessInfo.processInfo.systemUptime)
        }, context)
        IOHIDDeviceScheduleWithRunLoop(dev, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)

        while isRunning {
            CFRunLoopRunInMode(.defaultMode, 1.0, false)
        }
        IOHIDDeviceUnscheduleFromRunLoop(dev, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDDeviceClose(dev, IOOptionBits(kIOHIDOptionsTypeNone))
        device = nil
        runLoop = nil
    }
}
