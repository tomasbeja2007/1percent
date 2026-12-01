import SwiftData
import SwiftUI

/// Tab 1, Today: header with 2m Mode and streak, the Never Miss Twice rescue
/// banner, the live hero bubble, goal medallions and the Today's 1% card.
struct TodayView: View {
    let onStartFocus: (Habit, Bool) -> Void

    @Environment(\.modelContext) private var context
    @Query(sort: \Goal.sortOrder) private var goals: [Goal]
    @State private var celebrateTrigger = 0

    var body: some View {
        MomentumReader { profile, engine in
            screen(profile: profile, engine: engine)
        }
    }

    private func screen(profile: UserProfile, engine: MomentumEngine) -> some View {
        let lowEnergy = profile.lowEnergyModeDateKey == engine.todayKey
        let habits = goals.flatMap(\.habits).sorted { ($0.timeSlot, $0.title) < ($1.timeSlot, $1.title) }
        let rescueID = engine.yesterdayMissedHabit?.id
        let rescue = habits.first { $0.id == rescueID }

        return ScrollView {
            VStack(spacing: 20) {
                header(profile: profile, engine: engine, lowEnergy: lowEnergy)

                if let rescue {
                    RescueBanner(habitTitle: rescue.title) {
                        rescueHabit(rescue, engine: engine)
                    }
                    .transition(.morph.combined(with: .scale(scale: 0.97)))
                }

                TodayHeroBubble(
                    dayNumber: engine.dayNumber,
                    lowEnergy: lowEnergy,
                    votes: engine.votesToday,
                    total: engine.habits.count,
                    celebrateTrigger: celebrateTrigger
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 2)

                if !goals.isEmpty {
                    medallions(engine: engine)
                }

                habitsCard(habits: habits, engine: engine, lowEnergy: lowEnergy)
            }
            .padding(.horizontal, OnePercentTheme.Spacing.screen)
            .padding(.top, 8)
            .padding(.bottom, OnePercentTheme.Spacing.dockClearance)
            .animation(OnePercentMotion.checkIn, value: rescueID)
        }
        .scrollIndicators(.hidden)
        .onChange(of: engine.isTodayWon) { wasWon, isWon in
            guard isWon && !wasWon else { return }
            // Let the check-in tick land first, then the two-beat celebration.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                HapticsEngine.shared.dayComplete()
                celebrateTrigger += 1
            }
        }
    }

    // MARK: Header

    private func header(profile: UserProfile, engine: MomentumEngine, lowEnergy: Bool) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Today")
                    .font(.opLargeTitle)
                    .foregroundStyle(OnePercentTheme.pearl)
                Text("\(engine.today.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())) · Day \(engine.dayNumber)")
                    .font(.system(size: 17))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.silver)
            }
            Spacer(minLength: 8)
            HStack(spacing: 8) {
                GlassToggleChip(title: "2m Mode", isOn: lowEnergy) {
                    HapticsEngine.shared.lowEnergyToggle()
                    withAnimation(OnePercentMotion.checkIn) {
                        HabitActions.setLowEnergy(!lowEnergy, todayKey: engine.todayKey, profile: profile, in: context)
                    }
                }
                StreakPill(count: engine.currentStreak)
            }
            .padding(.top, 4)
        }
    }

    // MARK: Medallions

    private func medallions(engine: MomentumEngine) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(goals) { goal in
                NavigationLink(value: goal) {
                    VStack(spacing: 6) {
                        ObsidianOrbView(.medallion, progress: goal.progress(in: engine)) {
                            Image(systemName: goal.iconName)
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(OnePercentTheme.pearl)
                                .allowsHitTesting(false)
                        }
                        Text(goal.title)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(OnePercentTheme.pearl)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Text(goal.progressLabel(in: engine))
                            .font(.system(size: 13))
                            .monospacedDigit()
                            .foregroundStyle(OnePercentTheme.silver)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(goal.title), \(goal.progressLabel(in: engine))")
            }
        }
    }

    // MARK: Today's 1%

    private func habitsCard(habits: [Habit], engine: MomentumEngine, lowEnergy: Bool) -> some View {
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
            .animation(OnePercentMotion.checkIn, value: lowEnergy)

            if habits.isEmpty {
                Text("Add up to four goals in the Goals tab. Each one brings its daily 1% step here.")
                    .font(.opBody)
                    .foregroundStyle(OnePercentTheme.silver)
                    .padding(.vertical, 8)
            }

            ForEach(Array(habits.enumerated()), id: \.element.id) { index, habit in
                let kind = habit.kind(on: engine.todayKey)
                let isDone = kind?.isVote == true
                SwipeToFallback(isEnabled: !isDone, action: { logTwoMinute(habit, engine: engine) }) {
                    HabitCheckRow(
                        symbol: habit.goal?.iconName ?? "circle",
                        title: habit.title,
                        fallback: habit.twoMinuteFallback,
                        detail: detail(for: habit, kind: kind),
                        isDone: isDone,
                        lowEnergy: lowEnergy,
                        index: index,
                        showsDivider: index < habits.count - 1,
                        onToggle: { toggle(habit, engine: engine, lowEnergy: lowEnergy) },
                        onOpen: habit.timerSeconds == nil ? nil : { onStartFocus(habit, lowEnergy) }
                    )
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .obsidianCard()
    }

    private func detail(for habit: Habit, kind: CompletionKind?) -> String {
        var parts = [habit.anchorCue, habit.goal?.title ?? ""].filter { !$0.isEmpty }
        if let seconds = habit.timerSeconds, kind == nil {
            parts.append("\(seconds / 60) min focus")
        } else {
            parts.append(kind == .twoMinute ? "2m version done" : "2m fallback")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: Actions

    private func toggle(_ habit: Habit, engine: MomentumEngine, lowEnergy: Bool) {
        let key = engine.todayKey
        if habit.kind(on: key)?.isVote == true {
            HapticsEngine.shared.selection()
            withAnimation(OnePercentMotion.checkIn) {
                HabitActions.clear(habit, on: key, in: context)
            }
        } else {
            HapticsEngine.shared.checkIn()
            withAnimation(OnePercentMotion.checkIn) {
                HabitActions.record(habit, kind: lowEnergy ? .twoMinute : .full, on: key, in: context)
            }
        }
    }

    private func logTwoMinute(_ habit: Habit, engine: MomentumEngine) {
        HapticsEngine.shared.checkIn()
        withAnimation(OnePercentMotion.checkIn) {
            HabitActions.record(habit, kind: .twoMinute, on: engine.todayKey, in: context)
        }
    }

    /// "Do 2m": timed habits run a 2-minute Focus Timer; others log the 2-minute version now.
    private func rescueHabit(_ habit: Habit, engine: MomentumEngine) {
        if habit.timerSeconds != nil {
            onStartFocus(habit, true)
        } else {
            logTwoMinute(habit, engine: engine)
        }
    }
}

/// "Never Miss Twice — Yesterday slipped": one calm frosted banner with a pearl Do 2m button.
struct RescueBanner: View {
    let habitTitle: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(OnePercentTheme.silver)

            VStack(alignment: .leading, spacing: 2) {
                Text("Never Miss Twice — Yesterday slipped")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text("Hit the 2m version of \(habitTitle) to keep momentum alive")
                    .font(.system(size: 13))
                    .foregroundStyle(OnePercentTheme.silver)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: action) {
                Text("Do 2m")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.obsidian)
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .background(Capsule().fill(OnePercentTheme.pearlFill))
            }
            .buttonStyle(.pressable)
        }
        .padding(14)
        .obsidianGlass(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
