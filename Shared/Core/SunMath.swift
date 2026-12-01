import Foundation

/// The geometry and timing of the Today sunrise. Pure functions of elapsed
/// time, so the animation can be sampled at any refresh rate and every
/// storyboard pose can be reproduced exactly.
public enum SunMath {
    // MARK: Geometry

    /// Sun anchor as a fraction of the scene width.
    public static let anchorX: Double = 0.64
    /// Disk radius as a fraction of the scene height (about 29 pt in a 340 pt hero).
    public static let radiusRatio: Double = 0.085

    public static func radius(forSceneHeight height: Double) -> Double {
        min(34, max(10, height * radiusRatio))
    }

    /// Offset of the disk centre from the local ridge edge, positive downward.
    /// p = 0: the top of a warm sun is clearly visible. p = 0.5: most of the
    /// disk. p = 1: the whole disk has cleared the ridge with a thin gap.
    public static func centerOffset(fraction p: Double, radius r: Double) -> Double {
        r * (0.30 - 1.50 * clamp(p))
    }

    /// How much light the scene carries: never fully dark, full at p = 1.
    public static func light(fraction p: Double) -> Double { 0.3 + 0.7 * clamp(p) }

    /// Peak opacity of the apricot band along the horizon.
    public static func bandOpacity(fraction p: Double) -> Double { 0.10 + 0.22 * light(fraction: p) }

    /// Width of the warm band as a fraction of scene width.
    public static func bandWidth(fraction p: Double) -> Double { 0.55 + 0.75 * clamp(p) }

    // MARK: Timing

    public static let riseDuration: Double = 0.5
    public static let undoDuration: Double = 0.2
    public static let checkDuration: Double = 0.15
    public static let reduceMotionFade: Double = 0.1

    /// Storyboard keys (seconds, fraction of travel): F0, F4, F9, F18, F30.
    public static let riseKeys: [(t: Double, v: Double)] = [
        (0.000, 0.00),
        (0.067, 0.04),
        (0.150, 0.24),
        (0.300, 0.76),
        (0.500, 1.00),
    ]

    public static let checkKeys: [(t: Double, v: Double)] = [
        (0.000, 0.08),
        (0.067, 0.50),
        (0.150, 1.00),
    ]

    /// Fraction of travel completed `elapsed` seconds into a rise. Monotone,
    /// passes through every storyboard key, and settles with zero velocity.
    public static func riseTravel(elapsed: Double) -> Double {
        monotoneCubic(riseKeys, at: elapsed, endSlope: 0)
    }

    public static func checkProgress(elapsed: Double) -> Double {
        monotoneCubic(checkKeys, at: elapsed, endSlope: 0)
    }

    /// Undo eases back from the visible pose within 200 ms, decelerating.
    public static func undoTravel(elapsed: Double) -> Double {
        let t = clamp(elapsed / undoDuration)
        return 1 - pow(1 - t, 3)
    }

    /// Final headline dissolve: starts at F9 (150 ms), done by F18 (300 ms).
    public static func headlineDissolve(elapsed: Double) -> Double {
        let t = clamp((elapsed - 0.150) / 0.150)
        return t * t * (3 - 2 * t)
    }

    // MARK: Helpers

    public static func clamp(_ x: Double, _ lower: Double = 0, _ upper: Double = 1) -> Double {
        min(upper, max(lower, x))
    }

    /// Fritsch–Carlson monotone cubic Hermite interpolation.
    static func monotoneCubic(_ keys: [(t: Double, v: Double)], at x: Double, endSlope: Double? = nil) -> Double {
        guard let first = keys.first, let last = keys.last else { return 0 }
        if x <= first.t { return first.v }
        if x >= last.t { return last.v }
        let n = keys.count
        var delta = [Double](repeating: 0, count: n - 1)
        for i in 0..<(n - 1) {
            delta[i] = (keys[i + 1].v - keys[i].v) / (keys[i + 1].t - keys[i].t)
        }
        var m = [Double](repeating: 0, count: n)
        m[0] = delta[0]
        m[n - 1] = endSlope ?? delta[n - 2]
        for i in 1..<(n - 1) {
            m[i] = delta[i - 1] * delta[i] <= 0 ? 0 : (delta[i - 1] + delta[i]) / 2
        }
        for i in 0..<(n - 1) where delta[i] != 0 {
            let a = m[i] / delta[i], b = m[i + 1] / delta[i]
            let s = a * a + b * b
            if s > 9 {
                let tau = 3 / s.squareRoot()
                m[i] = tau * a * delta[i]
                m[i + 1] = tau * b * delta[i]
            }
        }
        var i = 0
        while i < n - 2, x > keys[i + 1].t { i += 1 }
        let h = keys[i + 1].t - keys[i].t
        let s = (x - keys[i].t) / h
        let s2 = s * s, s3 = s2 * s
        let h00 = 2 * s3 - 3 * s2 + 1
        let h10 = s3 - 2 * s2 + s
        let h01 = -2 * s3 + 3 * s2
        let h11 = s3 - s2
        return h00 * keys[i].v + h10 * h * m[i] + h01 * keys[i + 1].v + h11 * h * m[i + 1]
    }
}

/// A sun animation in flight: retargetable from whatever is on screen.
public struct SunMotion: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case rise, undo }

    public var from: Double
    public var to: Double
    public var start: Date
    public var kind: Kind

    public init(settledAt value: Double) {
        from = value
        to = value
        start = .distantPast
        kind = .rise
    }

    public var duration: Double { kind == .rise ? SunMath.riseDuration : SunMath.undoDuration }

    public func value(at date: Date) -> Double {
        let elapsed = date.timeIntervalSince(start)
        if elapsed >= duration { return to }
        if elapsed <= 0 { return from }
        let travel = kind == .rise ? SunMath.riseTravel(elapsed: elapsed) : SunMath.undoTravel(elapsed: elapsed)
        return from + (to - from) * travel
    }

    public func isSettled(at date: Date) -> Bool { date.timeIntervalSince(start) >= duration }

    /// Starts a new motion from the currently displayed value.
    public mutating func retarget(to target: Double, at date: Date) {
        let current = value(at: date)
        guard abs(target - to) > 0.0001 || !isSettled(at: date) else { return }
        kind = target >= current ? .rise : .undo
        from = current
        to = target
        start = date
    }

    public mutating func settle(at target: Double) {
        self = SunMotion(settledAt: target)
    }
}
