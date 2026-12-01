import CoreHaptics
import UIKit

/// Choreographed Core Haptics for 1%. Every pattern below is timed to its
/// matching visual in `OnePercentMotion`; call sites never build haptics inline.
final class HapticsEngine {
    static let shared = HapticsEngine()

    enum Pattern: CaseIterable {
        /// Sharp tap (0.65 / 0.80) + micro tick (0.35 / 0.90) at +85ms.
        case checkIn
        /// Crisp pop at 90ms (1.0 / 0.85) + warm hum 100–280ms fading 0.45 → 0 (sharpness 0.25).
        case bubblePop
        /// Soft double-tap at 0ms and 75ms (0.45 / 0.30).
        case lowEnergyToggle
        /// Ultra-light texture tick (0.18 / 0.60), throttled to every 45ms by `signatureTick()`.
        case signatureTick
        /// Two-beat celebration: 0ms (0.6 / 0.5) + 130ms (0.95 / 0.75).
        case dayComplete
        /// Quiet tick for tab changes and un-checking (0.40 / 0.40).
        case selection
        /// Finger lands on a live orb (0.30 / 0.20): soft, rounded contact.
        case orbTouch
    }

    private let supportsHaptics: Bool
    private var engine: CHHapticEngine?
    private var patterns: [Pattern: CHHapticPattern] = [:]
    private var needsStart = true
    private var lastSignatureTick: CFTimeInterval = 0
    private var foregroundObserver: NSObjectProtocol?
    private var holdPlayer: CHHapticAdvancedPatternPlayer?
    private static let signatureThrottle: CFTimeInterval = 0.045

    private init() {
        supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
        guard supportsHaptics else { return }
        makeEngine()
        for pattern in Pattern.allCases {
            patterns[pattern] = try? Self.build(pattern)
        }
        foregroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.needsStart = true
            self?.startIfNeeded()
        }
    }

    /// Spins the engine up ahead of the first interaction so the first tap is not late.
    func prepare() {
        startIfNeeded()
    }

    func play(_ pattern: Pattern) {
        guard supportsHaptics, let engine, let compiled = patterns[pattern] else { return }
        startIfNeeded()
        do {
            let player = try engine.makePlayer(with: compiled)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            needsStart = true
        }
    }

    func checkIn() { play(.checkIn) }
    func bubblePop() { play(.bubblePop) }
    func lowEnergyToggle() { play(.lowEnergyToggle) }
    func dayComplete() { play(.dayComplete) }
    func selection() { play(.selection) }
    func orbTouch() { play(.orbTouch) }

    /// Hold-to-confirm: a soft continuous hum that rises over `duration`.
    func startHoldRamp(duration: TimeInterval) {
        guard supportsHaptics, let engine else { return }
        stopHoldRamp()
        startIfNeeded()
        let hum = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.55),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.3)
            ],
            relativeTime: 0,
            duration: duration
        )
        let rise = CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: [
                CHHapticParameterCurve.ControlPoint(relativeTime: 0, value: 0.15),
                CHHapticParameterCurve.ControlPoint(relativeTime: duration, value: 1)
            ],
            relativeTime: 0
        )
        do {
            let pattern = try CHHapticPattern(events: [hum], parameterCurves: [rise])
            let player = try engine.makeAdvancedPlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
            holdPlayer = player
        } catch {
            needsStart = true
        }
    }

    func stopHoldRamp() {
        try? holdPlayer?.stop(atTime: CHHapticTimeImmediate)
        holdPlayer = nil
    }

    /// Call on every drag sample; plays at most once per 45ms.
    func signatureTick() {
        let now = CACurrentMediaTime()
        guard now - lastSignatureTick >= Self.signatureThrottle else { return }
        lastSignatureTick = now
        play(.signatureTick)
    }

    // MARK: Engine lifecycle

    private func makeEngine() {
        guard let engine = try? CHHapticEngine() else { return }
        engine.playsHapticsOnly = true
        engine.isAutoShutdownEnabled = false
        engine.stoppedHandler = { [weak self] _ in
            DispatchQueue.main.async { self?.needsStart = true }
        }
        engine.resetHandler = { [weak self] in
            DispatchQueue.main.async {
                self?.needsStart = true
                self?.startIfNeeded()
            }
        }
        self.engine = engine
    }

    private func startIfNeeded() {
        guard supportsHaptics, needsStart, let engine else { return }
        do {
            try engine.start()
            needsStart = false
        } catch {
            needsStart = true
        }
    }

    // MARK: Patterns

    private static func transient(_ time: TimeInterval, intensity: Float, sharpness: Float) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            ],
            relativeTime: time
        )
    }

    private static func build(_ pattern: Pattern) throws -> CHHapticPattern {
        switch pattern {
        case .checkIn:
            return try CHHapticPattern(events: [
                transient(0, intensity: 0.65, sharpness: 0.80),
                transient(0.085, intensity: 0.35, sharpness: 0.90)
            ], parameters: [])

        case .bubblePop:
            let hum = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.45),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.25)
                ],
                relativeTime: 0.10,
                duration: 0.18
            )
            let fade = CHHapticParameterCurve(
                parameterID: .hapticIntensityControl,
                controlPoints: [
                    CHHapticParameterCurve.ControlPoint(relativeTime: 0, value: 1),
                    CHHapticParameterCurve.ControlPoint(relativeTime: 0.18, value: 0)
                ],
                relativeTime: 0.10
            )
            return try CHHapticPattern(
                events: [transient(0.09, intensity: 1.0, sharpness: 0.85), hum],
                parameterCurves: [fade]
            )

        case .lowEnergyToggle:
            return try CHHapticPattern(events: [
                transient(0, intensity: 0.45, sharpness: 0.30),
                transient(0.075, intensity: 0.45, sharpness: 0.30)
            ], parameters: [])

        case .signatureTick:
            return try CHHapticPattern(events: [
                transient(0, intensity: 0.18, sharpness: 0.60)
            ], parameters: [])

        case .dayComplete:
            return try CHHapticPattern(events: [
                transient(0, intensity: 0.6, sharpness: 0.5),
                transient(0.13, intensity: 0.95, sharpness: 0.75)
            ], parameters: [])

        case .selection:
            return try CHHapticPattern(events: [
                transient(0, intensity: 0.40, sharpness: 0.40)
            ], parameters: [])

        case .orbTouch:
            return try CHHapticPattern(events: [
                transient(0, intensity: 0.30, sharpness: 0.20)
            ], parameters: [])
        }
    }
}
