import SwiftData
import SwiftUI

/// What the Focus Timer is running, and whether it is the 2-minute version.
struct FocusRequest: Identifiable {
    let id = UUID()
    let habit: Habit
    let duration: TimeInterval
    let isTwoMinute: Bool
}

/// The main app: three tabs under the floating dock, Goal Detail pushes, the
/// full-screen Focus Timer and the Sunday Review.
struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(DayClock.self) private var clock
    @Query private var profiles: [UserProfile]

    @State private var tab: AppTab = .today
    @State private var path = NavigationPath()
    @State private var focus: FocusRequest?
    @State private var isReviewPresented = false

    var body: some View {
        ZStack {
            OnePercentTheme.obsidian.ignoresSafeArea()

            if !profiles.isEmpty {
                NavigationStack(path: $path) {
                    ZStack(alignment: .bottom) {
                        OnePercentTheme.obsidian.ignoresSafeArea()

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
                .transition(.opacity)
            }

            if let focus {
                FocusTimerView(
                    sessionTitle: focus.isTwoMinute ? "2-Minute Version · 1%" : "Study Session · 1%",
                    subtitle: "\(focus.habit.anchorCue) · \(focus.isTwoMinute ? focus.habit.twoMinuteFallback : focus.habit.title)",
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
        .animation(OnePercentMotion.navigation, value: profiles.isEmpty)
        .task {
            StarterContent.seedIfNeeded(in: context)
            presentReviewIfDue()
        }
        .task {
            await clock.runMidnightTicks()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            clock.refresh()
            presentReviewIfDue()
        }
        .fullScreenCover(isPresented: $isReviewPresented) {
            SundayReviewView()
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

    private func startFocus(_ habit: Habit, twoMinute: Bool) {
        let seconds = twoMinute ? 120 : (habit.timerSeconds ?? 25 * 60)
        HapticsEngine.shared.selection()
        withAnimation(OnePercentMotion.navigation) {
            focus = FocusRequest(habit: habit, duration: TimeInterval(seconds), isTwoMinute: twoMinute)
        }
    }

    private func finishFocus(_ request: FocusRequest, outcome: FocusTimerOutcome) {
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
