import SwiftUI

/// Drives the horizon between saved states.
///
/// Saved state and presentation state are separate: the pose passed in is
/// always the truth, and this view only decides how to travel there. Motion is
/// sampled from elapsed time at the display's refresh rate, retargets from
/// whatever is visible, and stops completely once settled.
struct LiveHorizon: View {
    struct Key: Equatable {
        var pose: HorizonPose
        var day: DayKey
    }

    let pose: HorizonPose
    let day: DayKey

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var motion = SunMotion(settledAt: 0)
    @State private var neutral = false
    @State private var animating = false
    @State private var runID = 0
    // Reduce Motion: crossfade between static states.
    @State private var fadeFrom: HorizonPose?
    @State private var fadeOpacity: Double = 1
    @State private var didAppear = false

    var body: some View {
        ZStack {
            if let fadeFrom {
                HorizonScene(pose: fadeFrom)
            }
            TimelineView(.animation(minimumInterval: nil, paused: !animating)) { timeline in
                let value = animating ? motion.value(at: timeline.date) : motion.to
                HorizonScene(pose: HorizonPose(fraction: value, neutral: neutral))
            }
            .opacity(fadeOpacity)
        }
        .onAppear {
            guard !didAppear else { return }
            didAppear = true
            motion.settle(at: pose.fraction)
            neutral = pose.neutral
        }
        .onChange(of: Key(pose: pose, day: day)) { old, new in
            if old.day != new.day || old.pose.neutral != new.pose.neutral || reduceMotion {
                transitionStatically(from: currentPose(), to: new.pose, fade: reduceMotion || old.day == new.day)
            } else {
                rise(to: new.pose.fraction)
            }
        }
        .onChange(of: reduceMotion) { _, enabled in
            if enabled { settle() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { settle() }
        }
    }

    private func currentPose() -> HorizonPose {
        HorizonPose(fraction: animating ? motion.value(at: .now) : motion.to, neutral: neutral)
    }

    private func rise(to target: Double) {
        motion.retarget(to: target, at: .now)
        animating = true
        runID += 1
        let id = runID
        let wait = motion.duration + 0.05
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(wait))
            if id == runID, motion.isSettled(at: .now) { animating = false }
        }
    }

    private func settle() {
        runID += 1
        motion.settle(at: pose.fraction)
        neutral = pose.neutral
        animating = false
        fadeFrom = nil
        fadeOpacity = 1
    }

    private func transitionStatically(from old: HorizonPose, to new: HorizonPose, fade: Bool) {
        runID += 1
        animating = false
        motion.settle(at: new.fraction)
        neutral = new.neutral
        guard fade else {
            fadeFrom = nil
            fadeOpacity = 1
            return
        }
        fadeFrom = old
        fadeOpacity = 0
        let duration = reduceMotion ? SunMath.reduceMotionFade : 0.24
        withAnimation(.linear(duration: duration)) {
            fadeOpacity = 1
        } completion: {
            fadeFrom = nil
        }
    }
}
