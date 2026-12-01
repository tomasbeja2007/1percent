import SwiftUI

/// Countdown state that survives pausing. Remaining time is always derived
/// from the wall clock, so the display never drifts from real time.
struct FocusClock: Equatable {
    let duration: TimeInterval
    private(set) var endDate: Date?
    private(set) var pausedRemaining: TimeInterval?

    init(duration: TimeInterval, startingAt now: Date = .now) {
        self.duration = max(duration, 1)
        self.endDate = now.addingTimeInterval(self.duration)
    }

    var isRunning: Bool { endDate != nil }

    func remaining(at now: Date) -> TimeInterval {
        if let endDate { return max(0, endDate.timeIntervalSince(now)) }
        return pausedRemaining ?? duration
    }

    mutating func pause(at now: Date = .now) {
        guard let endDate else { return }
        pausedRemaining = max(0, endDate.timeIntervalSince(now))
        self.endDate = nil
    }

    mutating func resume(at now: Date = .now) {
        guard endDate == nil else { return }
        endDate = now.addingTimeInterval(pausedRemaining ?? duration)
        pausedRemaining = nil
    }
}

enum FocusTimerOutcome {
    /// Reached 00:00: the bubble popped and the habit auto-checks (viaTimer).
    case popped
    /// User took the 2-minute version.
    case twoMinuteDone
    /// User left without completing.
    case ended
}

/// Full-screen obsidian Focus / Study Timer.
///
/// At 00:00 the Bubble Pop plays: the bubble compresses to 0.96 over 90ms,
/// snaps to 1.05 → 1.0 on the bubble-pop spring, a hairline pearl shockwave
/// expands 1.0× → 1.55× while fading 0.85 → 0 over 420ms, and a specular flash
/// sweeps the glass, all synced to the Core Haptics pop and resonant hum.
struct FocusTimerView: View {
    let sessionTitle: String
    let subtitle: String
    let onFinish: (FocusTimerOutcome) -> Void

    @State private var clock: FocusClock
    @State private var popTrigger = 0
    @State private var hasFinished = false

    init(sessionTitle: String, subtitle: String, duration: TimeInterval,
         onFinish: @escaping (FocusTimerOutcome) -> Void) {
        self.sessionTitle = sessionTitle
        self.subtitle = subtitle
        self.onFinish = onFinish
        _clock = State(initialValue: FocusClock(duration: duration))
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.top, 8)

            Spacer(minLength: 12)

            TimelineView(.animation(paused: !clock.isRunning)) { context in
                let remaining = clock.remaining(at: context.date)
                bubble(remaining: remaining)
            }

            Spacer(minLength: 12)

            Text("Bubble pops & auto-checks at 00:00")
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(OnePercentTheme.pearl.opacity(0.9))
                .padding(.horizontal, 18)
                .frame(height: 40)
                .obsidianGlass(Capsule())

            HStack(spacing: 40) {
                GlassOrbButton(title: clock.isRunning ? "Pause" : "Resume", emphasized: true) {
                    HapticsEngine.shared.selection()
                    withAnimation(OnePercentMotion.checkIn) {
                        if clock.isRunning { clock.pause() } else { clock.resume() }
                    }
                }
                GlassOrbButton(title: "2m Done") {
                    finish(.twoMinuteDone)
                }
            }
            .padding(.top, 36)
            .disabled(hasFinished)

            Button("End") { finish(.ended) }
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(OnePercentTheme.pearl.opacity(0.85))
                .frame(minWidth: 88, minHeight: 44)
                .padding(.top, 18)
                .padding(.bottom, 8)
                .disabled(hasFinished)
        }
        .padding(.horizontal, OnePercentTheme.Spacing.screen)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(OnePercentTheme.obsidian.ignoresSafeArea())
        .task(id: clock.endDate) {
            guard clock.isRunning else { return }
            let remaining = clock.remaining(at: .now)
            try? await Task.sleep(for: .seconds(remaining))
            guard !Task.isCancelled else { return }
            pop()
        }
    }

    private var header: some View {
        ZStack {
            Text(sessionTitle)
                .eyebrowStyle(OnePercentTheme.pearl.opacity(0.9))
            HStack {
                Button {
                    finish(.ended)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.pearl)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Back")
                Spacer()
            }
        }
    }

    private func bubble(remaining: TimeInterval) -> some View {
        let seconds = Int(remaining.rounded(.up))
        let fraction = remaining / clock.duration

        return ObsidianOrbView(.focusTimer, progress: fraction, light: 0.55 + 0.45 * (1 - fraction)) {
            VStack(spacing: 6) {
                Text("Focus Timer")
                    .eyebrowStyle()
                Text(Self.format(seconds))
                    .font(.system(size: 64, weight: .light))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.pearl)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(OnePercentMotion.checkIn, value: seconds)
                Text(subtitle)
                    .font(.system(size: 15))
                    .foregroundStyle(OnePercentTheme.pearl.opacity(0.8))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 22)
            }
            .allowsHitTesting(false)
        }
        .modifier(BubblePopEffect(trigger: popTrigger, diameter: ObsidianOrbView<EmptyView>.Kind.focusTimer.diameter))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Focus timer, \(Self.format(seconds)) remaining")
    }

    private func pop() {
        guard !hasFinished else { return }
        hasFinished = true
        HapticsEngine.shared.bubblePop()
        popTrigger += 1
        let onFinish = onFinish
        DispatchQueue.main.asyncAfter(deadline: .now() + OnePercentMotion.popSettle) {
            onFinish(.popped)
        }
    }

    private func finish(_ outcome: FocusTimerOutcome) {
        guard !hasFinished else { return }
        hasFinished = true
        clock.pause()
        if outcome == .twoMinuteDone { HapticsEngine.shared.checkIn() }
        onFinish(outcome)
    }

    static func format(_ totalSeconds: Int) -> String {
        let s = max(0, totalSeconds)
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}

// MARK: - Bubble Pop

/// Keyframed Bubble Pop. The haptic pop lands at t = 0.09 s, exactly when the
/// compression releases into the snap.
struct BubblePopEffect: ViewModifier {
    let trigger: Int
    let diameter: CGFloat

    struct Values {
        var scale: CGFloat = 1
        var ringScale: CGFloat = 1
        var ringOpacity: Double = 0
        var flashOffset: CGFloat = -1.3
        var flashOpacity: Double = 0
    }

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: Values(), trigger: trigger) { view, value in
            view
                .scaleEffect(value.scale)
                .overlay {
                    // Specular flash sweeping across the glass.
                    LinearGradient(
                        colors: [.white.opacity(0), .white.opacity(0.9), .white.opacity(0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: diameter * 0.32, height: diameter * 1.4)
                    .rotationEffect(.degrees(24))
                    .offset(x: value.flashOffset * diameter * 0.62)
                    .frame(width: diameter, height: diameter)
                    .mask(Circle())
                    .opacity(value.flashOpacity)
                    .blendMode(.plusLighter)
                    .allowsHitTesting(false)
                }
                .overlay {
                    // Hairline pearl-silver shockwave.
                    Circle()
                        .stroke(OnePercentTheme.pearl, lineWidth: 1)
                        .frame(width: diameter, height: diameter)
                        .scaleEffect(value.ringScale)
                        .opacity(value.ringOpacity)
                        .shadow(color: .white.opacity(0.5), radius: 4)
                        .allowsHitTesting(false)
                }
        } keyframes: { _ in
            KeyframeTrack(\.scale) {
                CubicKeyframe(0.96, duration: OnePercentMotion.popCompress)
                SpringKeyframe(1.05, duration: 0.13, spring: OnePercentMotion.bubblePopSpring)
                SpringKeyframe(1.0, duration: 0.5, spring: OnePercentMotion.bubblePopSpring)
            }
            KeyframeTrack(\.ringScale) {
                LinearKeyframe(1.0, duration: OnePercentMotion.popCompress)
                SpringKeyframe(1.55, duration: OnePercentMotion.shockwave,
                               spring: OnePercentMotion.settle(OnePercentMotion.shockwave))
                MoveKeyframe(1.0)
            }
            KeyframeTrack(\.ringOpacity) {
                LinearKeyframe(0, duration: OnePercentMotion.popCompress)
                MoveKeyframe(0.85)
                SpringKeyframe(0, duration: OnePercentMotion.shockwave,
                               spring: OnePercentMotion.settle(OnePercentMotion.shockwave * 0.8))
                MoveKeyframe(0)
            }
            KeyframeTrack(\.flashOffset) {
                LinearKeyframe(-1.3, duration: OnePercentMotion.popCompress)
                SpringKeyframe(1.3, duration: 0.36, spring: OnePercentMotion.settle(0.36))
                MoveKeyframe(-1.3)
            }
            KeyframeTrack(\.flashOpacity) {
                LinearKeyframe(0, duration: OnePercentMotion.popCompress)
                CubicKeyframe(0.55, duration: 0.1)
                CubicKeyframe(0, duration: 0.26)
            }
        }
    }
}
