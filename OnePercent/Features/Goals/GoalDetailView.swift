import SwiftData
import SwiftUI

/// Goal Detail: the goal's orb, identity and target month, progress and pace,
/// a logger for measurable targets, its Daily 1% System and the 12-month roadmap.
struct GoalDetailView: View {
    let goal: Goal

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editor: GoalEditorTarget?

    var body: some View {
        MomentumReader { _, engine in
            ScrollView {
                VStack(spacing: 22) {
                    hero(engine: engine)

                    if let target = goal.targetValue, target > 0 {
                        TargetLogger(goal: goal, target: target)
                    }

                    ForEach(goal.sortedHabits) { habit in
                        DailySystemCard(habit: habit)
                    }

                    RoadmapCard(engine: engine)

                    Button {
                        HapticsEngine.shared.selection()
                        editor = .edit(goal)
                    } label: {
                        Text("Adjust Daily Step")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(OnePercentTheme.obsidian)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(Capsule().fill(OnePercentTheme.pearlFill))
                    }
                    .buttonStyle(.pressable)
                }
                .padding(.horizontal, OnePercentTheme.Spacing.screen)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
        .background(OnePercentTheme.obsidian.ignoresSafeArea())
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

        return VStack(spacing: 14) {
            ObsidianOrbView(.heroToday, progress: progress, light: max(progress, 0.35)) {
                Image(systemName: goal.iconName)
                    .font(.system(size: 76, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .allowsHitTesting(false)
            }
            .scaleEffect(0.7)
            .frame(width: 160, height: 160)

            VStack(spacing: 6) {
                Text(goal.title)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .multilineTextAlignment(.center)
                Text("Become a \(goal.identityLabel) · Target: \(engine.journeyEnd.formatted(.dateTime.month(.abbreviated).year()))")
                    .font(.system(size: 16))
                    .foregroundStyle(OnePercentTheme.silver)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 8) {
                PearlProgressBar(progress: progress)
                    .frame(height: 6)
                Text("\(goal.progressLabel(in: engine)) · \(percent)% complete · \(onPace ? "On track" : "Behind pace")")
                    .font(.system(size: 15))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.pearl.opacity(0.85))
                    .contentTransition(.numericText(value: progress))
            }
            .padding(.horizontal, 8)
        }
        .padding(.top, 4)
    }
}

/// − / + logger for measurable goals (books read, money saved).
private struct TargetLogger: View {
    let goal: Goal
    let target: Double

    @Environment(\.modelContext) private var context

    private var step: Double { target > 100 ? (target / 100).rounded() : 1 }

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Logged")
                    .eyebrowStyle()
                Text("\(Int(goal.currentValue)) of \(Int(target))")
                    .font(.system(size: 22, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.pearl)
                    .contentTransition(.numericText(value: goal.currentValue))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            stepButton("minus", delta: -step)
            stepButton("plus", delta: step)
        }
        .padding(18)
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
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(OnePercentTheme.pearl)
                .frame(width: 48, height: 48)
                .obsidianGlass(Circle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(delta > 0 ? "Add \(Int(step))" : "Remove \(Int(step))")
    }
}

/// "Your Daily 1% System": the step, its cue and time, the safety net and timer.
private struct DailySystemCard: View {
    let habit: Habit

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Your Daily 1% System")
                .font(.opHeadline)
                .foregroundStyle(OnePercentTheme.pearl)
                .padding(.bottom, 10)

            row("Daily step", habit.title)
            row("Habit cue", habit.anchorCue)
            row("Time", TimeSlot.label(habit.timeSlot))
            row("2-min fallback", habit.twoMinuteFallback)
            row("Focus timer", habit.timerSeconds.map { "\($0 / 60) min" } ?? "Off", divider: false)
        }
        .padding(18)
        .obsidianCard()
    }

    private func row(_ label: String, _ value: String, divider: Bool = true) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .foregroundStyle(OnePercentTheme.pearl.opacity(0.9))
            Spacer(minLength: 12)
            Text(value)
                .foregroundStyle(OnePercentTheme.pearl)
                .multilineTextAlignment(.trailing)
        }
        .font(.system(size: 16))
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) {
            if divider {
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 1)
            }
        }
    }
}

/// The 12-month roadmap in three phases, labelled with real month ranges from Day 1.
private struct RoadmapCard: View {
    let engine: MomentumEngine

    private struct Phase: Identifiable {
        let id: Int
        let firstMonth: Int
        let lastMonth: Int
        let title: String
    }

    private let phases = [
        Phase(id: 0, firstMonth: 0, lastMonth: 2, title: "Make it easy"),
        Phase(id: 1, firstMonth: 3, lastMonth: 7, title: "Make it automatic"),
        Phase(id: 2, firstMonth: 8, lastMonth: 11, title: "Make it who you are")
    ]

    var body: some View {
        let calendar = engine.calendar
        let monthsIn = calendar.dateComponents([.month], from: engine.startDay, to: engine.today).month ?? 0

        VStack(alignment: .leading, spacing: 14) {
            Text("12-Month Roadmap")
                .font(.opHeadline)
                .foregroundStyle(OnePercentTheme.pearl)

            ForEach(phases) { phase in
                let isCurrent = monthsIn >= phase.firstMonth && monthsIn <= phase.lastMonth
                let isDone = monthsIn > phase.lastMonth
                HStack(spacing: 12) {
                    Circle()
                        .fill(isCurrent ? OnePercentTheme.pearl : OnePercentTheme.dim)
                        .frame(width: 10, height: 10)
                        .shadow(color: .white.opacity(isCurrent ? 0.6 : 0), radius: 5)
                        .overlay {
                            if isDone {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 6, weight: .heavy))
                                    .foregroundStyle(OnePercentTheme.obsidian)
                            }
                        }
                    Text(range(phase, calendar: calendar))
                        .foregroundStyle(isCurrent ? OnePercentTheme.pearl : OnePercentTheme.silver)
                    Text("·").foregroundStyle(OnePercentTheme.dim)
                    Text(phase.title)
                        .foregroundStyle(isCurrent ? OnePercentTheme.pearl : OnePercentTheme.silver)
                }
                .font(.system(size: 16, weight: isCurrent ? .medium : .regular))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .obsidianCard()
    }

    private func range(_ phase: Phase, calendar: Calendar) -> String {
        let first = calendar.date(byAdding: .month, value: phase.firstMonth, to: engine.startDay) ?? engine.startDay
        let last = calendar.date(byAdding: .month, value: phase.lastMonth, to: engine.startDay) ?? engine.startDay
        let style = Date.FormatStyle.dateTime.month(.abbreviated)
        return "\(first.formatted(style))–\(last.formatted(style))"
    }
}
