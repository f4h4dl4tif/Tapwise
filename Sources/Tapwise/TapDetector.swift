import Foundation

/// Turns raw accelerometer samples into tap sequences and tap-and-hold events.
///
/// 1. Gravity and slow motion are removed with a fast exponential high-pass filter.
/// 2. Sharp spikes in the remaining signal become "peaks" (each is held for ~15 ms to capture
///    its true height and direction, then ringing is ignored for a refractory period).
/// 3. Peaks above the threshold that stand well clear of background vibration become taps.
///    Taps close together form a sequence, reported once no more taps can follow.
/// 4. Separately, a tap followed by a sustained small tilt of the Mac is reported as tap-and-hold.
final class TapDetector {
    struct Tap {
        var time: TimeInterval
        var amplitude: Double
        /// Unit direction of the impulse, sign-normalized so the dominant axis is positive.
        var direction: SIMD3<Double>
    }

    struct Config {
        var threshold: Double = 0.06        // g, minimum peak height for a tap
        var minGap: TimeInterval = 0.08     // fastest allowed gap between taps
        var maxGap: TimeInterval = 0.45     // slowest allowed gap between taps
        var maxCount = 2                    // the longest sequence any gesture needs
        var holdEnabled = false
        var holdThreshold = 0.004           // g of sustained tilt that counts as a press
    }

    /// Called on the sensor thread with a finished sequence (1…maxCount taps).
    var onSequence: ((_ taps: [Tap]) -> Void)?
    /// Tap-and-hold recognized; `time` is when the tap happened.
    var onHold: ((_ time: TimeInterval) -> Void)?
    /// Every spike above the noise floor (used by calibration), with its direction.
    var onPeak: ((_ amplitude: Double, _ direction: SIMD3<Double>, _ time: TimeInterval) -> Void)?
    /// Windowed maximum of the filtered signal (~30 per second), used by the live meter.
    var onLevel: ((_ level: Double) -> Void)?

    private let lock = NSLock()
    private var _config = Config()
    var config: Config {
        get { lock.lock(); defer { lock.unlock() }; return _config }
        set { lock.lock(); _config = newValue; lock.unlock() }
    }

    private let floor = 0.006
    private let peakHold: TimeInterval = 0.015
    private let refractory: TimeInterval = 0.07
    private let confirmDelay: TimeInterval = 0.15
    private let gravityTau: TimeInterval = 0.03
    private let backgroundTau: TimeInterval = 0.6

    private var gravity = SIMD3<Double>(0, 0, 0)
    private var hasGravity = false
    private var lastTime: TimeInterval = 0
    private var background = 0.0

    private var peakStart: TimeInterval?
    private var peakMax = 0.0
    private var peakVector = SIMD3<Double>(0, 0, 0)
    private var refractoryUntil: TimeInterval = 0

    private var taps: [Tap] = []
    private var quietUntil: TimeInterval = 0

    // Hold detection
    private var lowPass = SIMD3<Double>(0, 0, 0)
    private var baseline = SIMD3<Double>(0, 0, 0)
    private var lastStrongTap: TimeInterval = -10
    private var holdStart: TimeInterval?
    private var holdArmed = true

    private var levelMax = 0.0
    private var levelCount = 0

    func reset() {
        hasGravity = false
        taps.removeAll()
        peakStart = nil
        background = 0
        holdStart = nil
    }

    func process(x: Double, y: Double, z: Double, time: TimeInterval) {
        let sample = SIMD3<Double>(x, y, z)
        guard hasGravity else {
            gravity = sample; lowPass = sample; baseline = sample
            hasGravity = true; lastTime = time; return
        }
        let dt = max(0.0002, min(0.05, time - lastTime))
        lastTime = time
        let cfg = config

        let hp = sample - gravity
        gravity += (sample - gravity) * (1 - exp(-dt / gravityTau))
        let mag = (hp * hp).sum().squareRoot()

        // Background vibration (e.g. the Mac is being carried or the desk is shaking).
        background += (min(mag, 0.05) - background) * (1 - exp(-dt / backgroundTau))

        // Live level meter.
        levelMax = max(levelMax, mag)
        levelCount += 1
        if levelCount >= 26 {
            onLevel?(levelMax)
            levelMax = 0; levelCount = 0
        }

        // Peak tracking.
        if let start = peakStart {
            if mag > peakMax { peakMax = mag; peakVector = hp }
            if time - start >= peakHold {
                peakStart = nil
                refractoryUntil = start + refractory
                handlePeak(amplitude: peakMax, vector: peakVector, time: start, cfg: cfg)
            }
        } else if mag > floor && time >= refractoryUntil {
            peakStart = time
            peakMax = mag
            peakVector = hp
        }

        if cfg.holdEnabled { trackHold(sample: sample, dt: dt, time: time, cfg: cfg) }

        // Report a sequence once no further tap could belong to it.
        if let last = taps.last, holdStart == nil {
            let gap = time - last.time
            if (taps.count >= cfg.maxCount && gap >= confirmDelay) || gap > cfg.maxGap {
                emit()
            }
        }
    }

    private static func normalized(_ v: SIMD3<Double>) -> SIMD3<Double> {
        let len = (v * v).sum().squareRoot()
        guard len > 0 else { return v }
        var u = v / len
        let dominant = abs(u.x) > abs(u.y) ? (abs(u.x) > abs(u.z) ? u.x : u.z) : (abs(u.y) > abs(u.z) ? u.y : u.z)
        if dominant < 0 { u = -u }
        return u
    }

    private func handlePeak(amplitude: Double, vector: SIMD3<Double>, time: TimeInterval, cfg: Config) {
        let dir = TapDetector.normalized(vector)
        onPeak?(amplitude, dir, time)
        guard amplitude >= cfg.threshold else { return }
        guard amplitude >= background * 5 else { return }     // drowned in background motion
        lastStrongTap = time
        guard time >= quietUntil else {
            quietUntil = max(quietUntil, time + 0.5)          // keep waiting until the bumps stop
            return
        }
        if let last = taps.last {
            let gap = time - last.time
            if gap < cfg.minGap { return }
            if gap > cfg.maxGap { emit() }
        }
        taps.append(Tap(time: time, amplitude: amplitude, direction: dir))
        if taps.count > cfg.maxCount {
            // A burst of spikes is not a deliberate gesture; wait for things to settle.
            taps.removeAll()
            quietUntil = time + 0.6
        }
    }

    /// A press flexes the chassis or tilts the Mac very slightly; watch for a sustained shift
    /// in the slow-moving gravity vector shortly after a tap.
    private func trackHold(sample: SIMD3<Double>, dt: TimeInterval, time: TimeInterval, cfg: Config) {
        lowPass += (sample - lowPass) * (1 - exp(-dt / 0.08))
        let dev = lowPass - baseline
        let shift = (dev * dev).sum().squareRoot()
        let inRange = shift >= cfg.holdThreshold && shift < 0.06   // larger shifts mean the Mac moved

        if let start = holdStart {
            if !inRange {
                holdStart = nil
            } else if time - start >= 0.55 && holdArmed {
                holdArmed = false
                holdStart = nil
                taps.removeAll()                   // the tap belonged to the hold
                quietUntil = time + 0.4
                onHold?(lastStrongTap)
            }
        } else if inRange && holdArmed && time - lastStrongTap < 0.35 {
            holdStart = time
        }
        if shift < cfg.holdThreshold * 0.5 { holdArmed = true }
        // Baseline follows slowly, and freezes while a press might be happening.
        if holdStart == nil {
            baseline += (lowPass - baseline) * (1 - exp(-dt / (inRange ? 6 : 1.5)))
        }
    }

    private func emit() {
        let sequence = taps
        taps.removeAll()
        quietUntil = lastTime + 0.15
        guard !sequence.isEmpty else { return }
        onSequence?(sequence)
    }
}
