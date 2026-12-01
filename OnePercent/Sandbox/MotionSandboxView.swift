import SwiftUI

/// Phase 1 Motion Sandbox: every motion primitive of 1% on one device-testable
/// screen, before any real screens are built.
///
/// - Today: (a) breathing, touch- and tilt-reactive Today bubble, (b) live
///   check-in rows, (c) 2m Mode cross-morph, (d) Focus Timer with "Test 3s Bubble Pop".
/// - Goals: Orb Lab, every orb size with progress / pearl / ambient controls.
/// - Year: 12 monthly orbs plus a Haptics Lab that fires each pattern on its own.
/// - (e) The floating 3-tab dock with its `matchedGeometryEffect` pill switches between them.
struct MotionSandboxView: View {
    @State private var tab: AppTab = .today
    @State private var habits = SandboxHabit.samples
    @State private var lowEnergy = false
    @State private var streak = 0
    @State private var focus: FocusSession?
    @State private var dayCompleteTrigger = 0

    @State private var labProgress = 0.42
    @State private var labPearl = 0.0
    @State private var labAmbient = true

    /// Sandbox journey starts today, so the counter reads "Day 1" on any date.
    private let startDate = Calendar.current.startOfDay(for: .now)

    private var doneCount: Int { habits.filter(\.isDone).count }
    private var progress: Double { habits.isEmpty ? 0 : Double(doneCount) / Double(habits.count) }
    private var isDayComplete: Bool { !habits.isEmpty && doneCount == habits.count }

    private var dayNumber: Int {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: startDate, to: calendar.startOfDay(for: .now)).day ?? 0
        return days + 1
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            OnePercentTheme.obsidian.ignoresSafeArea()

            Group {
                switch tab {
                case .today:
                    todayScreen
                case .goals:
                    OrbLabView(habits: habits, progress: $labProgress, pearl: $labPearl, ambient: $labAmbient)
                case .year:
                    YearLabView(startDate: startDate, wonToday: isDayComplete)
                }
            }
            .id(tab)
            .transition(.morph)

            if focus == nil {
                FloatingTabDock(selection: $tab)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if let focus {
                FocusTimerView(
                    sessionTitle: "Study Session · 1%",
                    subtitle: "\(habits[focus.habitIndex].anchor) · \(habits[focus.habitIndex].title)",
                    duration: focus.duration
                ) { outcome in
                    finishFocus(focus, outcome: outcome)
                }
                .id(focus.id)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 1.04)),
                    removal: .opacity.combined(with: .scale(scale: 0.96))
                ))
                .zIndex(2)
            }
        }
    }

    // MARK: - Today

    private var todayScreen: some View {
        ScrollView {
            VStack(spacing: 22) {
                header
                heroBubble
                habitsCard
                sandboxControls
            }
            .padding(.horizontal, OnePercentTheme.Spacing.screen)
            .padding(.top, 8)
            .padding(.bottom, OnePercentTheme.Spacing.dockClearance)
        }
        .scrollIndicators(.hidden)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Today")
                    .font(.opLargeTitle)
                    .foregroundStyle(OnePercentTheme.pearl)
                Text("\(Date.now.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())) · Day \(dayNumber)")
                    .font(.system(size: 17))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.silver)
            }
            Spacer(minLength: 8)
            HStack(spacing: 8) {
                GlassToggleChip(title: "2m Mode", isOn: lowEnergy, action: toggleLowEnergy)
                StreakPill(count: streak)
            }
            .padding(.top, 4)
        }
    }

    private var heroBubble: some View {
        ObsidianOrbView(.heroToday, progress: progress, light: progress) {
            VStack(spacing: 6) {
                ZStack {
                    if lowEnergy {
                        Text("Low-Energy Day").eyebrowStyle().transition(.morph)
                    } else {
                        Text("1% Daily").eyebrowStyle().transition(.morph)
                    }
                }

                ZStack {
                    if lowEnergy {
                        Text("2-Min Safety Net")
                            .font(.system(size: 30, weight: .semibold))
                            .transition(.morph)
                    } else {
                        Text("Day \(dayNumber)")
                            .font(.system(size: 54, weight: .semibold))
                            .monospacedDigit()
                            .transition(.morph)
                    }
                }
                .foregroundStyle(OnePercentTheme.pearl)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

                ZStack {
                    if lowEnergy {
                        Text("Keep the identity alive").transition(.morph)
                    } else {
                        Text(statusLine)
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(doneCount)))
                            .transition(.morph)
                    }
                }
                .font(.system(size: 17))
                .foregroundStyle(OnePercentTheme.pearl.opacity(0.78))
            }
            .padding(.horizontal, 26)
            .animation(OnePercentMotion.checkIn, value: lowEnergy)
            .animation(OnePercentMotion.checkIn, value: doneCount)
            .allowsHitTesting(false)
        }
        .modifier(DayCompleteBreath(trigger: dayCompleteTrigger))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lowEnergy ? "Low-energy day, 2-minute safety net" : "Day \(dayNumber), \(statusLine)")
    }

    private var statusLine: String {
        switch doneCount {
        case 0: "Cast your first vote"
        case habits.count: "1% won today"
        default: "\(doneCount) of \(habits.count) votes cast"
        }
    }

    private var habitsCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            ZStack(alignment: .leading) {
                if lowEnergy {
                    Text("Today’s 2-Minute Fallbacks").transition(.morph)
                } else {
                    Text("Today’s 1%").transition(.morph)
                }
            }
            .font(.opHeadline)
            .foregroundStyle(OnePercentTheme.pearl)
            .padding(.bottom, 4)

            ForEach(habits.indices, id: \.self) { index in
                let habit = habits[index]
                HabitCheckRow(
                    symbol: habit.symbol,
                    title: habit.title,
                    fallback: habit.fallback,
                    detail: habit.detail,
                    isDone: habit.isDone,
                    lowEnergy: lowEnergy,
                    index: index,
                    showsDivider: index < habits.count - 1,
                    onToggle: { toggle(index) },
                    onOpen: habit.timerSeconds == nil ? nil : {
                        openFocus(index, duration: TimeInterval(habit.timerSeconds ?? 0))
                    }
                )
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .obsidianCard()
    }

    private var sandboxControls: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Motion Sandbox").eyebrowStyle()

            Button {
                if let index = habits.firstIndex(where: { $0.timerSeconds != nil }) {
                    openFocus(index, duration: 3)
                }
            } label: {
                Text("Test 3s Bubble Pop")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.obsidian)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Capsule().fill(OnePercentTheme.pearlFill))
            }
            .buttonStyle(.pressable)

            Button {
                HapticsEngine.shared.selection()
                withAnimation(OnePercentMotion.checkIn) {
                    if isDayComplete { streak = max(0, streak - 1) }
                    for index in habits.indices { habits[index].isDone = false }
                }
            } label: {
                Text("Reset today")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .obsidianGlass(Capsule())
            }
            .buttonStyle(.pressable)

            Text("Press and drag on the bubble, tilt the phone, check every habit to win the day, or tap “Ship one feature” for a 25-minute session.")
                .font(.opCaption)
                .foregroundStyle(OnePercentTheme.silver.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .obsidianCard()
    }

    // MARK: - Actions

    private func toggleLowEnergy() {
        HapticsEngine.shared.lowEnergyToggle()
        withAnimation(OnePercentMotion.checkIn) {
            lowEnergy.toggle()
        }
    }

    private func toggle(_ index: Int) {
        if habits[index].isDone {
            HapticsEngine.shared.selection()
        } else {
            HapticsEngine.shared.checkIn()
        }
        setDone(index, !habits[index].isDone)
    }

    private func setDone(_ index: Int, _ done: Bool) {
        let wasComplete = isDayComplete
        withAnimation(OnePercentMotion.checkIn) {
            habits[index].isDone = done
        }
        if !wasComplete && isDayComplete {
            celebrateDay()
        } else if wasComplete && !isDayComplete {
            withAnimation(OnePercentMotion.checkIn) { streak = max(0, streak - 1) }
        }
    }

    /// 100% day: two-beat haptic after the check-in tick, full pearl rim, 1.03× breath.
    private func celebrateDay() {
        withAnimation(OnePercentMotion.checkIn) { streak += 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            HapticsEngine.shared.dayComplete()
            dayCompleteTrigger += 1
        }
    }

    private func openFocus(_ index: Int, duration: TimeInterval) {
        HapticsEngine.shared.selection()
        withAnimation(OnePercentMotion.navigation) {
            focus = FocusSession(habitIndex: index, duration: duration)
        }
    }

    private func finishFocus(_ session: FocusSession, outcome: FocusTimerOutcome) {
        withAnimation(OnePercentMotion.navigation) {
            focus = nil
        }
        switch outcome {
        case .popped, .twoMinuteDone:
            // Let the timer settle away first so the check lands on Today in view.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                if !habits[session.habitIndex].isDone {
                    setDone(session.habitIndex, true)
                }
            }
        case .ended:
            break
        }
    }
}

// MARK: - Sandbox model

struct SandboxHabit: Identifiable {
    let id: String
    let symbol: String
    let title: String
    let fallback: String
    let anchor: String
    let goal: String
    let timerSeconds: Int?
    var isDone = false

    var detail: String { "\(anchor) · \(goal) · 2m fallback" }

    static let samples: [SandboxHabit] = [
        SandboxHabit(id: "run", symbol: "figure.run", title: "Run 10 minutes",
                     fallback: "Put on shoes + walk 2 min", anchor: "After waking", goal: "Marathon", timerSeconds: nil),
        SandboxHabit(id: "read", symbol: "book", title: "Read 10 pages",
                     fallback: "Read 1 page", anchor: "After coffee", goal: "24 Books", timerSeconds: nil),
        SandboxHabit(id: "ship", symbol: "sparkles", title: "Ship one feature",
                     fallback: "Write 1 line of code", anchor: "Deep work", goal: "Launch App", timerSeconds: 25 * 60),
        SandboxHabit(id: "spend", symbol: "dollarsign", title: "Log daily spending",
                     fallback: "Open budget app", anchor: "Before bed", goal: "Save $10k", timerSeconds: nil)
    ]
}

struct FocusSession: Identifiable, Equatable {
    let id = UUID()
    let habitIndex: Int
    let duration: TimeInterval
}

/// The gentle 1.03× breath when the day reaches 100%.
struct DayCompleteBreath: ViewModifier {
    let trigger: Int

    struct Values {
        var scale: CGFloat = 1
    }

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: Values(), trigger: trigger) { view, value in
            view.scaleEffect(value.scale)
        } keyframes: { _ in
            KeyframeTrack(\.scale) {
                SpringKeyframe(1.03, duration: 0.42, spring: OnePercentMotion.breathSpring)
                SpringKeyframe(1.0, duration: 0.9, spring: OnePercentMotion.breathSpring)
            }
        }
    }
}
