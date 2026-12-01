import SwiftData
import SwiftUI

/// Tab 1, Today. Dense and calm: the day's name in serif with one small orb
/// beside it, the week as dates with won-day bars, a one-line Never Miss Twice
/// rescue, habits grouped by the part of the day they belong to, and goals.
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
        let parts = DayPart.group(habits)

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header(profile: profile, engine: engine, lowEnergy: lowEnergy)
                WeekStrip(engine: engine)

                if let rescue {
                    RescueLine(habitTitle: rescue.title) {
                        rescueHabit(rescue, engine: engine)
                    }
                    .transition(.morph)
                }

                if habits.isEmpty {
                    Text("Add up to four goals in the Goals tab. Each one brings its daily 1% step here.")
                        .font(.opBody)
                        .foregroundStyle(OnePercentTheme.silver)
                        .padding(.vertical, 8)
                }

                ForEach(parts, id: \.part) { group in
                    VStack(alignment: .leading, spacing: 0) {
                        SectionLabel(title: group.part.title, count: group.habits.count, symbol: group.part.symbol)
                            .padding(.bottom, 2)
                        ForEach(Array(group.habits.enumerated()), id: \.element.id) { index, habit in
                            row(habit, engine: engine, lowEnergy: lowEnergy,
                                index: group.offset + index, isLast: index == group.habits.count - 1)
                        }
                    }
                }

                if !goals.isEmpty {
                    goalsGrid(engine: engine)
                }
            }
            .padding(.horizontal, OnePercentTheme.Spacing.screen)
            .padding(.top, 6)
            .padding(.bottom, OnePercentTheme.Spacing.dockClearance)
            .animation(OnePercentMotion.checkIn, value: rescueID)
        }
        .scrollIndicators(.hidden)
        .hazeBackground(engine.todayProgress)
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
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(engine.today.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                    .eyebrowStyle()
                Spacer()
                HStack(spacing: 6) {
                    GlassToggleChip(title: "2 min", isOn: lowEnergy) {
                        HapticsEngine.shared.lowEnergyToggle()
                        withAnimation(OnePercentMotion.checkIn) {
                            HabitActions.setLowEnergy(!lowEnergy, todayKey: engine.todayKey, profile: profile, in: context)
                        }
                    }
                    .accessibilityLabel("2-minute mode")
                    StreakPill(count: engine.currentStreak)
                }
            }
            .frame(height: 30)

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(engine.today.formatted(.dateTime.weekday(.wide)))
                        .font(.opDisplay)
                        .foregroundStyle(OnePercentTheme.pearl)
                    ZStack(alignment: .leading) {
                        if lowEnergy {
                            Text("Low-energy day · 2-minute versions count").transition(.morph)
                        } else {
                            Text(statusLine(engine)).transition(.morph)
                        }
                    }
                    .font(.system(size: 13))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.silver)
                    .contentTransition(.numericText(value: Double(engine.votesToday)))
                    .animation(OnePercentMotion.checkIn, value: lowEnergy)
                    .animation(OnePercentMotion.checkIn, value: engine.votesToday)
                }
                Spacer(minLength: 8)
                ObsidianOrbView(.medallion, progress: engine.todayProgress) {
                    Text("\(Int((engine.todayProgress * 100).rounded()))%")
                        .font(.opNumber(15))
                        .monospacedDigit()
                        .foregroundStyle(OnePercentTheme.pearl)
                        .contentTransition(.numericText(value: engine.todayProgress))
                        .animation(OnePercentMotion.checkIn, value: engine.todayProgress)
                        .allowsHitTesting(false)
                }
                .modifier(DayCompleteBreath(trigger: celebrateTrigger))
                .accessibilityLabel("Today \(Int((engine.todayProgress * 100).rounded())) percent")
            }
        }
    }

    private func statusLine(_ engine: MomentumEngine) -> String {
        let total = engine.habits.count
        let votes = engine.votesToday
        let day = "Day \(engine.dayNumber)"
        if total == 0 { return day }
        if votes == 0 { return "\(day) · cast your first vote" }
        if votes >= total { return "\(day) · 1% won today" }
        return "\(day) · \(votes) of \(total) votes"
    }

    // MARK: Rows

    private func row(_ habit: Habit, engine: MomentumEngine, lowEnergy: Bool, index: Int, isLast: Bool) -> some View {
        let kind = habit.kind(on: engine.todayKey)
        let isDone = kind?.isVote == true
        let trailing: String? = kind == .twoMinute ? "2m" : habit.timerSeconds.map { "\($0 / 60)m" }

        return SwipeToFallback(isEnabled: !isDone, action: { logTwoMinute(habit, engine: engine) }) {
            HabitCheckRow(
                symbol: habit.goal?.iconName ?? "circle",
                title: habit.title,
                fallback: habit.twoMinuteFallback,
                detail: "\(TimeSlot.label(habit.timeSlot)) · \(habit.anchorCue)",
                trailing: trailing,
                isDone: isDone,
                lowEnergy: lowEnergy,
                index: index,
                showsDivider: !isLast,
                onToggle: { toggle(habit, engine: engine, lowEnergy: lowEnergy) },
                onOpen: habit.timerSeconds == nil ? nil : { onStartFocus(habit, lowEnergy) }
            )
        }
    }

    // MARK: Goals

    private func goalsGrid(engine: MomentumEngine) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title: "Goals", count: goals.count, symbol: "flag")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(goals) { goal in
                    NavigationLink(value: goal) {
                        GoalTile(goal: goal, engine: engine)
                    }
                    .buttonStyle(PressableStyle(pressedScale: 0.97))
                }
            }
        }
        .padding(.top, 4)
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

// MARK: - Parts of the day

enum DayPart: Int, CaseIterable {
    case morning, midday, evening

    var title: String {
        switch self {
        case .morning: "Morning"
        case .midday: "Midday"
        case .evening: "Evening"
        }
    }

    var symbol: String {
        switch self {
        case .morning: "sunrise"
        case .midday: "sun.max"
        case .evening: "moon.stars"
        }
    }

    static func of(minutes: Int) -> DayPart {
        switch minutes {
        case ..<(12 * 60): .morning
        case ..<(17 * 60): .midday
        default: .evening
        }
    }

    struct Group {
        let part: DayPart
        let habits: [Habit]
        /// Position of the first habit in the whole list, for the 2m Mode stagger.
        let offset: Int
    }

    static func group(_ habits: [Habit]) -> [Group] {
        var offset = 0
        return allCases.compactMap { part in
            let members = habits.filter { of(minutes: $0.timeSlot) == part }
            guard !members.isEmpty else { return nil }
            defer { offset += members.count }
            return Group(part: part, habits: members, offset: offset)
        }
    }
}

// MARK: - Week strip

/// The current week as dates; a thin bar under each day fills with its votes.
struct WeekStrip: View {
    let engine: MomentumEngine

    var body: some View {
        let calendar = engine.calendar
        let days = engine.week(containing: engine.today)

        HStack(spacing: 4) {
            ForEach(days, id: \.self) { day in
                let isToday = calendar.isDate(day, inSameDayAs: engine.today)
                let isTracked = day >= engine.startDay && day <= engine.today
                let progress = isTracked ? engine.progress(on: day) : 0

                VStack(spacing: 3) {
                    Text(day.formatted(.dateTime.weekday(.narrow)))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(OnePercentTheme.dim)
                    Text(day.formatted(.dateTime.day()))
                        .font(.system(size: 15, weight: isToday ? .semibold : .medium))
                        .monospacedDigit()
                        .foregroundStyle(isToday ? OnePercentTheme.pearl : (isTracked ? OnePercentTheme.silver : OnePercentTheme.dim))
                    PearlProgressBar(progress: progress)
                        .frame(width: 18, height: 3)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background {
                    if isToday {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.white.opacity(0.06))
                            .overlay {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(OnePercentTheme.hairline, lineWidth: 1)
                            }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(day.formatted(.dateTime.weekday(.wide).day())), \(Int((progress * 100).rounded())) percent")
            }
        }
    }
}

// MARK: - Rescue line

/// "Never miss twice." One compact line with a pearl Do 2m button.
struct RescueLine: View {
    let habitTitle: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(OnePercentTheme.silver)
            (Text("Never miss twice. ").fontWeight(.semibold).foregroundColor(OnePercentTheme.pearl)
                + Text("\(habitTitle) slipped yesterday.").foregroundColor(OnePercentTheme.silver))
                .font(.system(size: 13))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: action) {
                TagChip(title: "Do 2m", isOn: true)
                    .frame(minHeight: OnePercentTheme.tapHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Do the 2-minute version of \(habitTitle)")
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .frame(minHeight: 48)
        .obsidianGlass(RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous))
    }
}

// MARK: - Goal tile

/// Compact goal tile: icon, name, progress label and a thin line.
struct GoalTile: View {
    let goal: Goal
    let engine: MomentumEngine

    var body: some View {
        let progress = goal.progress(in: engine)

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                IconTile(symbol: goal.iconName, size: 26)
                Text(goal.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                PearlProgressBar(progress: progress)
                    .frame(height: 3)
                Text(goal.progressLabel(in: engine))
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.silver)
            }
        }
        .padding(10)
        .obsidianCard()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
