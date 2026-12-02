import SwiftData
import SwiftUI

/// What the Focus Timer is running, and whether it is the 2-minute version.
struct FocusRequest: Identifiable {
    let id = UUID()
    let habit: Habit
    let duration: TimeInterval
    let isTwoMinute: Bool
}

/// New installs go through onboarding; once the pact is sealed the main app
/// opens on Day 1: three tabs under the floating dock, Goal Detail pushes,
/// the Focus Timer, the Sunday Review, milestone unlocks and reminder sync.
struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(DayClock.self) private var clock
    @Query private var profiles: [UserProfile]
    @Query private var habits: [Habit]

    @State private var tab: AppTab = .today
    @State private var path = NavigationPath()
    @State private var focus: FocusRequest?
    @State private var focusSetup: Habit?
    @State private var isReviewPresented = false
    #if DEBUG
    @State private var isDebugSettingsPresented = false
    #endif

    var body: some View {
        ZStack {
            OnePercentTheme.obsidian.ignoresSafeArea()

            if profiles.isEmpty {
                onboarding
                    .transition(.opacity)
            } else {
                mainApp
                    .transition(.opacity.combined(with: .scale(scale: 1.02)))
            }
        }
        .animation(OnePercentMotion.navigation, value: profiles.isEmpty)
        .task {
            #if DEBUG
            applyDebugLaunch()
            #endif
            presentReviewIfDue()
            await HealthSync.sync(habits: habits, in: context)
        }
        .task {
            await clock.runMidnightTicks()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            clock.refresh()
            presentReviewIfDue()
            Task { await HealthSync.sync(habits: habits, in: context) }
        }
    }

    private var onboarding: some View {
        #if DEBUG
        if let step = DebugLaunch.onboardingStep {
            return OnboardingCoordinator(startAt: step, state: DebugLaunch.sampleOnboarding())
        }
        #endif
        return OnboardingCoordinator()
    }

    private var mainApp: some View {
        ZStack {
            NavigationStack(path: $path) {
                ZStack(alignment: .bottom) {
                    tabContent
                        .id(tab)
                        .transition(.morph)

                    FloatingTabDock(selection: $tab)
                }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Goal.self) { goal in
                    GoalDetailView(goal: goal)
                }
            }

            if let focus {
                FocusTimerView(
                    sessionTitle: focus.isTwoMinute ? "2-minute version · 1%" : "Focus session · 1%",
                    subtitle: "\(focus.habit.anchorCue) · \(focus.isTwoMinute ? focus.habit.twoMinuteFallback : focus.habit.title)",
                    duration: focus.duration,
                    upNext: upNext(after: focus.habit),
                    onClockChange: { clock in
                        FocusActivityController.sync(
                            habitTitle: focus.isTwoMinute ? focus.habit.twoMinuteFallback : focus.habit.title,
                            anchorCue: focus.habit.anchorCue,
                            clock: clock,
                            isTwoMinute: focus.isTwoMinute
                        )
                    }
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

            MomentumReader { profile, engine in
                ZStack {
                    ReminderSync(profile: profile, engine: engine, habits: habits)
                    if focus == nil {
                        MilestoneCelebration(profile: profile, engine: engine)
                    }
                }
            }
            .zIndex(3)
        }
        .fullScreenCover(isPresented: $isReviewPresented) {
            SundayReviewView()
        }
        #if DEBUG
        .sheet(isPresented: $isDebugSettingsPresented) {
            if let profile = profiles.first { SettingsView(profile: profile) }
        }
        #endif
        .sheet(item: $focusSetup) { habit in
            FocusSetupSheet(habit: habit) { minutes, twoMinute in
                focusSetup = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    beginFocus(habit, seconds: twoMinute ? 120 : minutes * 60, twoMinute: twoMinute)
                }
            }
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch tab {
        case .today:
            TodayView(onStartFocus: startFocus)
        case .goals:
            GoalsView()
        case .year:
            YearView(onOpenReview: {
                HapticsEngine.shared.selection()
                isReviewPresented = true
            })
        }
    }

    // MARK: Focus Timer

    /// Full sessions open the setup sheet first; 2-minute versions start straight away.
    private func startFocus(_ habit: Habit, twoMinute: Bool) {
        HapticsEngine.shared.selection()
        if twoMinute {
            beginFocus(habit, seconds: 120, twoMinute: true)
        } else {
            focusSetup = habit
        }
    }

    private func beginFocus(_ habit: Habit, seconds: Int, twoMinute: Bool) {
        withAnimation(OnePercentMotion.navigation) {
            focus = FocusRequest(habit: habit, duration: TimeInterval(seconds), isTwoMinute: twoMinute)
        }
    }

    /// The next habit later today that hasn't been done yet.
    private func upNext(after habit: Habit) -> String? {
        let key = DayKey.string(for: .now, calendar: .current)
        return habits
            .filter { $0.id != habit.id && $0.timeSlot >= habit.timeSlot && $0.kind(on: key)?.isVote != true }
            .sorted { $0.timeSlot < $1.timeSlot }
            .first
            .map { "\($0.title) · \(TimeSlot.label($0.timeSlot))" }
    }

    private func finishFocus(_ request: FocusRequest, outcome: FocusTimerOutcome) {
        FocusActivityController.end()
        withAnimation(OnePercentMotion.navigation) {
            focus = nil
        }
        guard outcome != .ended else { return }

        let kind: CompletionKind = (outcome == .twoMinuteDone || request.isTwoMinute) ? .twoMinute : .full
        let dateKey = DayKey.string(for: .now, calendar: .current)
        // Let the timer settle away first so the check lands on Today in view.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            withAnimation(OnePercentMotion.checkIn) {
                HabitActions.record(request.habit, kind: kind, on: dateKey,
                                    viaTimer: outcome == .popped, in: context)
            }
        }
    }

    // MARK: Debug launch

    #if DEBUG
    /// Opens a tab or screen from launch arguments (see `DebugLaunch`).
    private func applyDebugLaunch() {
        if let debugTab = DebugLaunch.tab { tab = debugTab }
        let timed = habits.first { $0.timerSeconds != nil } ?? habits.first
        switch DebugLaunch.screen {
        case "review":
            isReviewPresented = true
        case "focus":
            if let timed { beginFocus(timed, seconds: 25 * 60, twoMinute: false) }
        case "setup":
            focusSetup = timed
        case "goal":
            if let goal = timed?.goal { path.append(goal) }
        case "settings":
            isDebugSettingsPresented = true
        case "milestone":
            profiles.first?.celebratedMilestones = []
        default:
            break
        }
    }
    #endif

    // MARK: Sunday Review

    /// Shown automatically on Sunday evenings, once per week, from the second day on.
    private func presentReviewIfDue() {
        guard let profile = profiles.first, !isReviewPresented, focus == nil else { return }
        let calendar = Calendar.current
        let now = Date()
        guard calendar.component(.weekday, from: now) == 1,
              calendar.component(.hour, from: now) >= 17,
              !calendar.isDate(profile.startDate, inSameDayAs: now),
              profile.lastSundayReviewWeekKey != DayKey.week(for: now, calendar: calendar)
        else { return }
        isReviewPresented = true
    }
}
