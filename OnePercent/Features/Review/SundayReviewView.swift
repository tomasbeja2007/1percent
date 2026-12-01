import SwiftData
import SwiftUI

/// The 60-second Sunday 1% Review: three cards (the week, the most skipped
/// habit with one-tap fixes, next week's pace) and "Lock in next week".
struct SundayReviewView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var habits: [Habit]
    @Query private var goals: [Goal]

    @State private var page = 0
    @State private var appliedFix: Fix?

    private enum Fix: Equatable {
        case shrunk, moved(Int)
    }

    var body: some View {
        MomentumReader { profile, engine in
            let insight = engine.weeklyReviewInsight()

            VStack(alignment: .leading, spacing: 0) {
                progressBar
                    .padding(.top, 12)

                HStack {
                    Text("Sunday Review").eyebrowStyle()
                    Spacer()
                    Button {
                        finish(profile: profile)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(OnePercentTheme.pearl)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Close")
                }
                .padding(.top, 14)

                TabView(selection: $page.animation(OnePercentMotion.navigation)) {
                    weekCard(insight).tag(0)
                    skippedCard(insight).tag(1)
                    paceCard(engine: engine).tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                Button {
                    if page < 2 {
                        HapticsEngine.shared.selection()
                        withAnimation(OnePercentMotion.navigation) { page += 1 }
                    } else {
                        HapticsEngine.shared.dayComplete()
                        finish(profile: profile)
                    }
                } label: {
                    Text(page < 2 ? "Next" : "Lock in next week")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.obsidian)
                        .frame(maxWidth: .infinity)
                        .frame(height: 58)
                        .background(Capsule().fill(OnePercentTheme.pearlFill))
                        .contentTransition(.opacity)
                }
                .buttonStyle(.pressable)
                .padding(.bottom, 8)
            }
            .padding(.horizontal, OnePercentTheme.Spacing.screen)
        }
        .background(OnePercentTheme.obsidian.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private var progressBar: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { index in
                Capsule()
                    .fill(index <= page ? OnePercentTheme.pearl : Color.white.opacity(0.14))
                    .frame(height: 3)
            }
        }
        .animation(OnePercentMotion.navigation, value: page)
    }

    // MARK: Cards

    private func weekCard(_ insight: MomentumEngine.WeeklyInsight) -> some View {
        VStack(alignment: .leading, spacing: 28) {
            Text(insight.headline.replacingOccurrences(of: ". ", with: ".\n"))
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(OnePercentTheme.pearl)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 22) {
                ObsidianOrbView(.heroToday, progress: 0, light: 1, pearl: 1)
                    .scaleEffect(0.62)
                    .frame(width: 136, height: 136)

                VStack(alignment: .leading, spacing: 14) {
                    reviewStat("\(insight.daysWon)/\(insight.days)", "Days Won")
                    reviewStat("\(insight.votesCast)", "Votes Cast")
                    reviewStat("\(Int((insight.neverMissedTwiceRate * 100).rounded()))%", "Never Missed Twice")
                }
                Spacer(minLength: 0)
            }
            .padding(18)
            .obsidianCard()

            Spacer(minLength: 0)
        }
        .padding(.top, 22)
    }

    private func reviewStat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(.system(size: 26, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(OnePercentTheme.pearl)
            Text(label)
                .font(.system(size: 14))
                .foregroundStyle(OnePercentTheme.pearl.opacity(0.85))
        }
    }

    private func skippedCard(_ insight: MomentumEngine.WeeklyInsight) -> some View {
        let skipped = insight.mostSkipped
        let habit = habits.first { $0.id == skipped?.habit.id }

        return VStack(alignment: .leading, spacing: 22) {
            Text(skipped == nil ? "Nothing slipped." : "One small tweak.")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(OnePercentTheme.pearl)

            VStack(alignment: .leading, spacing: 16) {
                Text("Most skipped this week").eyebrowStyle()

                if let skipped, let habit {
                    Text("\(habit.title) · Missed \(skipped.misses)× around \(TimeSlot.label(habit.timeSlot))")
                        .font(.system(size: 17))
                        .foregroundStyle(OnePercentTheme.pearl)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 12) {
                        fixButton(
                            title: appliedFix == .shrunk ? "Shrunk ✓" : "Shrink to 2 min",
                            isApplied: appliedFix == .shrunk
                        ) {
                            HabitActions.shrinkToTwoMinutes(habit, in: context)
                            appliedFix = .shrunk
                        }
                        let target = suggestedSlot(for: habit.timeSlot)
                        fixButton(
                            title: appliedFix == .moved(target) ? "Moved ✓" : "Move to \(TimeSlot.label(target))",
                            isApplied: appliedFix == .moved(target)
                        ) {
                            HabitActions.move(habit, toMinutes: target, in: context)
                            appliedFix = .moved(target)
                        }
                    }
                    .disabled(appliedFix != nil)
                } else {
                    Text("Every habit got a vote or a protected day. Keep the system exactly as it is.")
                        .font(.system(size: 17))
                        .foregroundStyle(OnePercentTheme.pearl)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .obsidianCard()

            Spacer(minLength: 0)
        }
        .padding(.top, 22)
    }

    private func fixButton(title: String, isApplied: Bool, action: @escaping () -> Void) -> some View {
        Button {
            HapticsEngine.shared.checkIn()
            withAnimation(OnePercentMotion.checkIn, action)
        } label: {
            Text(title)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(isApplied ? OnePercentTheme.obsidian : OnePercentTheme.pearl)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(isApplied ? AnyShapeStyle(OnePercentTheme.pearlFill) : AnyShapeStyle(Color.white.opacity(0.06)))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
                }
        }
        .buttonStyle(.pressable)
    }

    private func paceCard(engine: MomentumEngine) -> some View {
        let count = goals.count
        let months = engine.projectedCompletionMonths
        let onTrack = months <= MomentumEngine.journeyMonths
        let goalsText = count == 1 ? "your goal" : "all \(count) goals"

        return VStack(alignment: .leading, spacing: 22) {
            Text(onTrack ? "On track." : "Smaller steps.")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(OnePercentTheme.pearl)

            VStack(alignment: .leading, spacing: 12) {
                Text("Next week").eyebrowStyle()
                Text(count == 0
                     ? "Add a goal to start forecasting."
                     : onTrack
                        ? "At this pace, you stay on track for \(goalsText)."
                        : "At this pace, \(goalsText) take \(months) months. Lean on the 2-minute versions to close the gap.")
                    .font(.system(size: 17))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Current streak: \(engine.currentStreak) · Day \(engine.dayNumber)")
                    .font(.system(size: 15))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.silver)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .obsidianCard()

            Spacer(minLength: 0)
        }
        .padding(.top, 22)
    }

    // MARK: Actions

    /// Morning slots move to the evening; everything else moves to 8:00 AM.
    private func suggestedSlot(for minutes: Int) -> Int {
        minutes <= 8 * 60 ? 19 * 60 : 8 * 60
    }

    private func finish(profile: UserProfile) {
        profile.lastSundayReviewWeekKey = DayKey.week(for: .now, calendar: .current)
        HabitActions.save(context)
        dismiss()
    }
}
