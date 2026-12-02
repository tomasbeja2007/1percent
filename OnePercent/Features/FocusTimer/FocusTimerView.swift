import SwiftUI

/// Countdown state that survives pausing. Remaining time is always derived
/// from the wall clock, so the display never drifts from real time.
struct FocusClock: Equatable {
    private(set) var duration: TimeInterval
    let startedAt: Date
    private(set) var endDate: Date?
    private(set) var pausedRemaining: TimeInterval?

    init(duration: TimeInterval, startingAt now: Date = .now) {
        self.duration = max(duration, 1)
        self.startedAt = now
        self.endDate = now.addingTimeInterval(self.duration)
    }

    var isRunning: Bool { endDate != nil }

    func remaining(at now: Date) -> TimeInterval {
        if let endDate { return max(0, endDate.timeIntervalSince(now)) }
        return pausedRemaining ?? duration
    }

    /// When the session will end if it keeps running from `now`.
    func projectedEnd(at now: Date) -> Date {
        endDate ?? now.addingTimeInterval(pausedRemaining ?? duration)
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

    /// "+1 min": extends the session and its total length.
    mutating func extend(by seconds: TimeInterval) {
        duration += seconds
        if let endDate {
            self.endDate = endDate.addingTimeInterval(seconds)
        } else {
            pausedRemaining = (pausedRemaining ?? 0) + seconds
        }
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

/// Full-screen Focus Timer.
///
/// At 00:00 the Bubble Pop plays: the bubble compresses to 0.96 over 90ms,
/// snaps to 1.05 → 1.0 on the bubble-pop spring, a hairline pearl shockwave
/// expands 1.0× → 1.55× while fading 0.85 → 0 over 420ms, and a specular flash
/// sweeps the glass, all synced to the Core Haptics pop and resonant hum.
struct FocusTimerView: View {
    let sessionTitle: String
    let subtitle: String
    var upNext: String?
    var onClockChange: ((FocusClock) -> Void)?
    let onFinish: (FocusTimerOutcome) -> Void

    @State private var clock: FocusClock
    @State private var popTrigger = 0
    @State private var hasFinished = false
    @State private var isConfirmingLeave = false

    init(sessionTitle: String, subtitle: String, duration: TimeInterval, upNext: String? = nil,
         onClockChange: ((FocusClock) -> Void)? = nil,
         onFinish: @escaping (FocusTimerOutcome) -> Void) {
        self.sessionTitle = sessionTitle
        self.subtitle = subtitle
        self.upNext = upNext
        self.onClockChange = onClockChange
        self.onFinish = onFinish
        _clock = State(initialValue: FocusClock(duration: duration))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                header
                    .padding(.top, 4)

                VStack(spacing: 2) {
                    Text("Focus")
                        .font(.opDisplay)
                        .foregroundStyle(OnePercentTheme.pearl)
                    Text(subtitle)
                        .font(.system(size: 13))
                        .foregroundStyle(OnePercentTheme.silver)
                        .lineLimit(1)
                }
                .padding(.top, 6)

                TimelineView(.animation(paused: !clock.isRunning)) { context in
                    let remaining = clock.remaining(at: context.date)
                    VStack(spacing: 16) {
                        bubble(remaining: remaining)
                            .scaleEffect(0.8)
                            .frame(height: 270)
                        controls
                        facts(now: context.date)
                    }
                }
                .padding(.top, 4)

                if let upNext {
                    HStack(spacing: 10) {
                        Text("Up next").eyebrowStyle()
                        Text(upNext)
                            .font(.system(size: 13))
                            .foregroundStyle(OnePercentTheme.pearl.opacity(0.85))
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.top, 14)
                }

                Spacer(minLength: 12)

                Text("Bubble pops & auto-checks at 00:00")
                    .font(.system(size: 11))
                    .foregroundStyle(OnePercentTheme.silver.opacity(0.8))
                    .padding(.bottom, 10)

                HoldButton(title: "Hold to end early") { finish(.ended) }
                    .disabled(hasFinished)
                    .padding(.bottom, 8)
            }
            .padding(.horizontal, OnePercentTheme.Spacing.screen)
            .blur(radius: isConfirmingLeave ? 8 : 0)

            if isConfirmingLeave {
                LeaveEarlyCard(
                    onLeave: { finish(.ended) },
                    onStay: { withAnimation(OnePercentMotion.navigation) { isConfirmingLeave = false } }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .hazeBackground(0.6)
        .onAppear { onClockChange?(clock) }
        .onChange(of: clock) { _, updated in onClockChange?(updated) }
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
            Text(sessionTitle).eyebrowStyle(OnePercentTheme.pearl.opacity(0.85))
            HStack {
                Button {
                    HapticsEngine.shared.selection()
                    withAnimation(OnePercentMotion.navigation) { isConfirmingLeave = true }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.pearl)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Leave focus")
                Spacer()
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 28) {
            Button {
                HapticsEngine.shared.selection()
                withAnimation(OnePercentMotion.checkIn) { clock.extend(by: 60) }
            } label: {
                Text("+1 min")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .frame(width: 72, height: 44)
            }
            .buttonStyle(.pressable)

            Button {
                HapticsEngine.shared.selection()
                withAnimation(OnePercentMotion.checkIn) {
                    if clock.isRunning { clock.pause() } else { clock.resume() }
                }
            } label: {
                Image(systemName: clock.isRunning ? "pause.fill" : "play.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(OnePercentTheme.obsidian)
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(OnePercentTheme.pearlFill))
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressableStyle(pressedScale: 0.92))
            .accessibilityLabel(clock.isRunning ? "Pause" : "Resume")

            Button {
                finish(.twoMinuteDone)
            } label: {
                Text("2m done")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .frame(width: 72, height: 44)
            }
            .buttonStyle(.pressable)
        }
        .disabled(hasFinished)
    }

    private func facts(now: Date) -> some View {
        let style = Date.FormatStyle(date: .omitted, time: .shortened)
        return StatStrip(items: [
            (clock.startedAt.formatted(style), "Started"),
            (clock.projectedEnd(at: now).formatted(style), "Ends"),
            ("\(Int(clock.duration / 60)) min", "Length")
        ], valueSize: 17)
    }

    private func bubble(remaining: TimeInterval) -> some View {
        let seconds = Int(remaining.rounded(.up))
        let fraction = remaining / clock.duration

        return ObsidianOrbView(.focusTimer, progress: fraction, light: 0.55 + 0.45 * (1 - fraction)) {
            VStack(spacing: 4) {
                Text("Focus timer").eyebrowStyle()
                Text(Self.format(seconds))
                    .font(.system(size: 60, weight: .light))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.pearl)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(OnePercentMotion.checkIn, value: seconds)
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

/// Opal-style "Leave early?" card: hold to leave, or keep going.
private struct LeaveEarlyCard: View {
    let onLeave: () -> Void
    let onStay: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "figure.walk.departure")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(OnePercentTheme.pearl)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(OnePercentTheme.glassFill))
            VStack(spacing: 4) {
                Text("Leave early?")
                    .font(.opTitle)
                    .foregroundStyle(OnePercentTheme.pearl)
                Text("This session won’t count. The 2-minute version still would.")
                    .font(.system(size: 13))
                    .foregroundStyle(OnePercentTheme.silver)
                    .multilineTextAlignment(.center)
            }
            HoldButton(title: "Hold to leave", action: onLeave)
            Button("Keep going", action: onStay)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(OnePercentTheme.pearl)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .padding(18)
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(OnePercentTheme.raised)
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(OnePercentTheme.hairline, lineWidth: 1)
                }
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
    }
}

// MARK: - Setup sheet

/// Before a session: choose the length, then hold to start (Opal), or take
/// the 2-minute version straight away.
struct FocusSetupSheet: View {
    let habit: Habit
    let onStart: (_ minutes: Int, _ twoMinute: Bool) -> Void

    @State private var minutes: Int

    private static let presets = [10, 15, 25, 45, 60]

    init(habit: Habit, onStart: @escaping (_ minutes: Int, _ twoMinute: Bool) -> Void) {
        self.habit = habit
        self.onStart = onStart
        _minutes = State(initialValue: max(1, (habit.timerSeconds ?? 25 * 60) / 60))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                IconTile(symbol: habit.goal?.iconName ?? "timer", size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(habit.title)
                        .font(.opTitle)
                        .foregroundStyle(OnePercentTheme.pearl)
                        .lineLimit(1)
                    Text("\(habit.anchorCue) · \(TimeSlot.label(habit.timeSlot))")
                        .font(.system(size: 12))
                        .foregroundStyle(OnePercentTheme.silver)
                }
            }

            HStack(spacing: 10) {
                stepButton("minus") { minutes = max(1, minutes - (minutes > 10 ? 5 : 1)) }
                Text("\(minutes) min")
                    .font(.opNumber(26))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.pearl)
                    .contentTransition(.numericText(value: Double(minutes)))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .obsidianGlass(RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous))
                stepButton("plus") { minutes = min(180, minutes + (minutes >= 10 ? 5 : 1)) }
            }

            HStack(spacing: 6) {
                ForEach(Self.presets, id: \.self) { preset in
                    Button {
                        HapticsEngine.shared.selection()
                        withAnimation(OnePercentMotion.checkIn) { minutes = preset }
                    } label: {
                        TagChip(title: "\(preset)m", isOn: minutes == preset)
                            .frame(minHeight: 36)
                    }
                    .buttonStyle(.pressable)
                }
            }

            VStack(spacing: 8) {
                HoldButton(title: "Hold to start", duration: 0.6) {
                    onStart(minutes, false)
                }
                Button {
                    onStart(2, true)
                } label: {
                    Text("Start the 2-minute version: \(habit.twoMinuteFallback)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(OnePercentTheme.silver)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 8)
        .presentationDetents([.height(360)])
        .presentationBackground(OnePercentTheme.raised)
        .presentationCornerRadius(24)
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            HapticsEngine.shared.selection()
            withAnimation(OnePercentMotion.checkIn, action)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(OnePercentTheme.pearl)
                .frame(width: 50, height: 50)
                .obsidianGlass(RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(symbol == "plus" ? "More time" : "Less time")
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
