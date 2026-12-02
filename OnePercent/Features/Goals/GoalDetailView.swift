import SwiftData
import SwiftUI

/// Goal Detail: a medium orb under the haze, the goal and its identity,
/// progress and pace, a logger for measurable targets, the daily system as a
/// sentence, the last four weeks for this goal and the 12-month roadmap.
struct GoalDetailView: View {
    let goal: Goal

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editor: GoalEditorTarget?

    var body: some View {
        MomentumReader { _, engine in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    hero(engine: engine)

                    if let target = goal.targetValue, target > 0 {
                        TargetLogger(goal: goal, target: target)
                    }

                    ForEach(goal.sortedHabits) { habit in
                        DailySystemCard(habit: habit)
                        HistoryGrid(habit: habit, engine: engine)
                    }

                    RoadmapCard(engine: engine)

                    Button("Adjust daily step") {
                        HapticsEngine.shared.selection()
                        editor = .edit(goal)
                    }
                    .buttonStyle(.pearl)
                }
                .padding(.horizontal, OnePercentTheme.Spacing.screen)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .hazeBackground(goal.progress(in: engine))
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { editor = .edit(goal) }
                    .foregroundStyle(OnePercentTheme.pearl)
            }
        }
        .sheet(item: $editor) { target in
            GoalEditorView(target: target) { deleted in
                // Pop first, then delete, so this screen never renders a deleted goal.
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                    context.delete(deleted)
                    HabitActions.save(context)
                }
            }
        }
    }

    private func hero(engine: MomentumEngine) -> some View {
        let progress = goal.progress(in: engine)
        let percent = Int((progress * 100).rounded())
        let onPace = engine.projectedCompletionMonths <= MomentumEngine.journeyMonths

        return VStack(spacing: 12) {
            ObsidianOrbView(.heroToday, progress: progress, light: max(progress, 0.3)) {
                Image(systemName: goal.iconName)
                    .font(.system(size: 64, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .allowsHitTesting(false)
            }
            .scaleEffect(0.5)
            .frame(width: 112, height: 112)

            VStack(spacing: 3) {
                Text(goal.title)
                    .font(.opDisplay)
                    .foregroundStyle(OnePercentTheme.pearl)
                    .multilineTextAlignment(.center)
                Text("Becoming a \(goal.identityLabel) · by \(engine.journeyEnd.formatted(.dateTime.month(.abbreviated).year()))")
                    .font(.system(size: 13))
                    .foregroundStyle(OnePercentTheme.silver)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 6) {
                PearlProgressBar(progress: progress)
                    .frame(height: 4)
                HStack {
                    Text("\(goal.progressLabel(in: engine)) · \(percent)% complete")
                    Spacer()
                    Text(onPace ? "On track" : "Behind pace")
                }
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(OnePercentTheme.silver)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }
}

/// − / + logger for measurable goals (books read, money saved).
private struct TargetLogger: View {
    let goal: Goal
    let target: Double

    @Environment(\.modelContext) private var context

    private var step: Double { target > 100 ? (target / 100).rounded() : 1 }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Logged").eyebrowStyle()
                Text("\(Int(goal.currentValue)) of \(Int(target))")
                    .font(.opNumber(20))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.pearl)
                    .contentTransition(.numericText(value: goal.currentValue))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            stepButton("minus", delta: -step)
            stepButton("plus", delta: step)
        }
        .padding(14)
        .obsidianCard()
    }

    private func stepButton(_ symbol: String, delta: Double) -> some View {
        Button {
            HapticsEngine.shared.checkIn()
            withAnimation(OnePercentMotion.checkIn) {
                goal.currentValue = min(target, max(0, goal.currentValue + delta))
                HabitActions.save(context)
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(OnePercentTheme.pearl)
                .frame(width: 44, height: 44)
                .obsidianGlass(RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(delta > 0 ? "Add \(Int(step))" : "Remove \(Int(step))")
    }
}

/// The daily system as one sentence, with its time and timer underneath.
private struct DailySystemCard: View {
    let habit: Habit

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(title: "Your daily 1%", symbol: "repeat")
            (Text("\(habit.anchorCue), ").foregroundColor(OnePercentTheme.silver)
                + Text(habit.title.lowercasedFirst).foregroundColor(OnePercentTheme.pearl)
                + Text(". On hard days, ").foregroundColor(OnePercentTheme.silver)
                + Text(habit.twoMinuteFallback.lowercasedFirst).foregroundColor(OnePercentTheme.pearl)
                + Text(".").foregroundColor(OnePercentTheme.silver))
                .font(.system(size: 19, weight: .regular, design: .serif))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                TagChip(title: TimeSlot.label(habit.timeSlot), symbol: "clock")
                if let seconds = habit.timerSeconds {
                    TagChip(title: "\(seconds / 60) min focus", symbol: "timer")
                }
                if HealthLink(habit: habit) != .off {
                    TagChip(title: HealthLink(habit: habit).title, symbol: "heart")
                } else {
                    TagChip(title: "2m counts", symbol: "checkmark")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The last 28 days for one habit: full votes bright, 2-minute votes dimmer.
private struct HistoryGrid: View {
    let habit: Habit
    let engine: MomentumEngine

    var body: some View {
        let days = (0..<28).map { engine.day(offset: -27 + $0, from: engine.today) }
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 14)

        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title: "Last 4 weeks", symbol: "square.grid.3x3")
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(days, id: \.self) { day in
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(fill(for: day))
                        .aspectRatio(1, contentMode: .fit)
                        .overlay {
                            if engine.calendar.isDate(day, inSameDayAs: engine.today) {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .strokeBorder(OnePercentTheme.pearl.opacity(0.7), lineWidth: 1)
                            }
                        }
                }
            }
            HStack(spacing: 12) {
                legend(OnePercentTheme.pearl, "Full")
                legend(OnePercentTheme.pearl.opacity(0.45), "2 min")
                legend(Color.white.opacity(0.06), "Missed")
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Last four weeks for \(habit.title)")
    }

    private func fill(for day: Date) -> Color {
        guard day >= engine.startDay else { return Color.white.opacity(0.025) }
        switch habit.kind(on: engine.key(day)) {
        case .full: return OnePercentTheme.pearl
        case .twoMinute: return OnePercentTheme.pearl.opacity(0.45)
        case .grace: return OnePercentTheme.silver.opacity(0.25)
        default: return Color.white.opacity(0.06)
        }
    }

    private func legend(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2, style: .continuous).fill(color).frame(width: 9, height: 9)
            Text(label).font(.system(size: 11)).foregroundStyle(OnePercentTheme.silver)
        }
    }
}

/// The 12-month roadmap as a vertical timeline in three phases, labelled with
/// real month ranges from Day 1.
private struct RoadmapCard: View {
    let engine: MomentumEngine

    private struct Phase: Identifiable {
        let id: Int
        let firstMonth: Int
        let lastMonth: Int
        let title: String
        let detail: String
    }

    private let phases = [
        Phase(id: 0, firstMonth: 0, lastMonth: 2, title: "Make it easy",
              detail: "Show up daily. The 2-minute version counts."),
        Phase(id: 1, firstMonth: 3, lastMonth: 7, title: "Make it automatic",
              detail: "The cue does the remembering for you."),
        Phase(id: 2, firstMonth: 8, lastMonth: 11, title: "Make it who you are",
              detail: "Votes add up to an identity.")
    ]

    var body: some View {
        let calendar = engine.calendar
        let monthsIn = calendar.dateComponents([.month], from: engine.startDay, to: engine.today).month ?? 0

        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title: "12-month roadmap", symbol: "point.topleft.down.to.point.bottomright.curvepath")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(phases) { phase in
                    let isCurrent = monthsIn >= phase.firstMonth && monthsIn <= phase.lastMonth
                    let isDone = monthsIn > phase.lastMonth
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 0) {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(isCurrent || isDone ? OnePercentTheme.pearl : OnePercentTheme.dim)
                                .frame(width: 10, height: 10)
                                .shadow(color: .white.opacity(isCurrent ? 0.6 : 0), radius: 5)
                                .padding(.top, 4)
                            if phase.id < phases.count - 1 {
                                Rectangle()
                                    .fill(OnePercentTheme.divider)
                                    .frame(width: 1)
                                    .frame(maxHeight: .infinity)
                            }
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(phase.title)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(isCurrent ? OnePercentTheme.pearl : OnePercentTheme.silver)
                                Text(range(phase, calendar: calendar))
                                    .font(.system(size: 12))
                                    .foregroundStyle(OnePercentTheme.dim)
                            }
                            Text(phase.detail)
                                .font(.system(size: 12))
                                .foregroundStyle(OnePercentTheme.silver.opacity(0.8))
                        }
                        .padding(.bottom, 14)
                    }
                }
            }
        }
    }

    private func range(_ phase: Phase, calendar: Calendar) -> String {
        let first = calendar.date(byAdding: .month, value: phase.firstMonth, to: engine.startDay) ?? engine.startDay
        let last = calendar.date(byAdding: .month, value: phase.lastMonth, to: engine.startDay) ?? engine.startDay
        let style = Date.FormatStyle.dateTime.month(.abbreviated)
        return "\(first.formatted(style))–\(last.formatted(style))"
    }
}

private extension String {
    /// "Run 10 minutes" → "run 10 minutes", for reading inside a sentence.
    var lowercasedFirst: String {
        guard let first else { return self }
        return first.lowercased() + dropFirst()
    }
}
