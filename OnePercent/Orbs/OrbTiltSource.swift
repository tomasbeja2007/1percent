import CoreMotion
import Foundation

/// Device tilt for the live orbs. Every visible orb shares one CoreMotion stream;
/// it starts when the first orb appears and stops when the last one leaves.
///
/// The value is deliberately not observable: orbs already redraw every frame in
/// `TimelineView(.animation)`, so they read `current` once per frame instead of
/// invalidating SwiftUI 100 times a second.
final class OrbTiltSource {
    static let shared = OrbTiltSource()

    /// Tilt relative to how the phone is being held, each axis in -1...1.
    /// x > 0: right edge dipped. y > 0: top edge tipped up toward the viewer.
    private(set) var current = SIMD2<Double>(0, 0)

    private let manager = CMMotionManager()
    private let queue = OperationQueue()
    private var subscribers = 0
    private var reference: SIMD2<Double>?
    private let lock = NSLock()

    /// How far gravity must move (in g) to reach full tilt.
    private let range = 0.32
    /// Low-pass on the raw signal so the light glides rather than jitters.
    private let smoothing = 0.18
    /// The neutral holding angle slowly follows the hand, so a phone laid flat
    /// or held upright both settle back to centre after a few seconds.
    private let referenceDrift = 0.006

    private init() {
        queue.name = "onepercent.orb-tilt"
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .userInteractive
    }

    func subscribe() {
        lock.lock(); defer { lock.unlock() }
        subscribers += 1
        guard subscribers == 1, manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 100.0
        manager.startDeviceMotionUpdates(to: queue) { [weak self] motion, _ in
            guard let self, let gravity = motion?.gravity else { return }
            self.ingest(SIMD2(gravity.x, gravity.y))
        }
    }

    func unsubscribe() {
        lock.lock(); defer { lock.unlock() }
        subscribers = max(0, subscribers - 1)
        guard subscribers == 0 else { return }
        manager.stopDeviceMotionUpdates()
        reference = nil
        current = .zero
    }

    private func ingest(_ gravity: SIMD2<Double>) {
        let base = reference ?? gravity
        let nextReference = base + (gravity - base) * referenceDrift
        reference = nextReference

        let raw = (gravity - nextReference) / range
        let target = SIMD2(min(max(raw.x, -1), 1), min(max(-raw.y, -1), 1))
        current += (target - current) * smoothing
    }
}
