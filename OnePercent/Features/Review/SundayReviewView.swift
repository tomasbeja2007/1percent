import SwiftData
import SwiftUI

/// The 60-second Sunday 1% Review as three story cards: your week, the most
/// skipped habit with one-tap fixes, and next week's pace. Swipe or tap Next.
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
                    .padding(.top, 10)

                HStack {
                    Text("Sunday Review").eyebrowStyle()
                    Spacer()
                    Button {
                        finish(profile: profile)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(OnePercentTheme.pearl)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Close")
                }

                TabView(selection: $page.animation(OnePercentMotion.navigation)) {
                    weekCard(insight).tag(0)
                    skippedCard(insight).tag(1)
                    paceCard(engine: engine).tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                if page < 2 {
                    Button("Next") {
                        HapticsEngine.shared.selection()
                        withAnimation(OnePercentMotion.navigation) { page += 1 }
                    }
                    .buttonStyle(.glow)
                    .padding(.bottom, 8)
                } else {
                    Button("Lock in next week") {
                        HapticsEngine.shared.dayComplete()
                        finish(profile: profile)
                    }
                    .buttonStyle(.pearl)
                    .padding(.bottom, 8)
                }
            }
            .padding(.horizontal, OnePercentTheme.Spacing.screen)
        }
        .hazeBackground(0.5)
        .preferredColorScheme(.dark)
    }

    private var progressBar: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { index in
                Capsule()
                    .fill(index <= page ? OnePercentTheme.pearl : Color.white.opacity(0.14))
                    .frame(height: 2)
            }
        }
        .animation(OnePercentMotion.navigation, value: page)
    }

    // MARK: Cards

    private func weekCard(_ insight: MomentumEngine.WeeklyInsight) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(insight.headline.replacingOccurrences(of: ". ", with: ".\n"))
                .font(.system(size: 34, weight: .regular, design: .serif))
                .foregroundStyle(OnePercentTheme.pearl)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 16) {
                ObsidianOrbView(.heroToday, progress: insight.winRate, light: 1, pearl: insight.winRate)
                    .scaleEffect(0.42)
                    .frame(width: 92, height: 92)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(insight.percent)%")
                        .font(.opNumber(30))
                        .monospacedDigit()
                        .foregroundStyle(OnePercentTheme.pearl)
                    Text("of this week’s votes cast")
                        .font(.system(size: 13))
                        .foregroundStyle(OnePercentTheme.silver)
                }
            }

            StatStrip(items: [
                ("\(insight.daysWon)/\(insight.days)", "Days won"),
                ("\(insight.votesCast)", "Votes cast"),
                ("\(Int((insight.neverMissedTwiceRate * 100).rounded()))%", "Never missed twice")
            ], valueSize: 20)

            Spacer(minLength: 0)
        }
        .padding(.top, 14)
    }

    private func skippedCard(_ insight: MomentumEngine.WeeklyInsight) -> some View {
        let skipped = insight.mostSkipped
        let habit = habits.first { $0.id == skipped?.habit.id }

        return VStack(alignment: .leading, spacing: 20) {
            Text(skipped == nil ? "Nothing slipped." : "One small tweak.")
                .font(.system(size: 34, weight: .regular, design: .serif))
                .foregroundStyle(OnePercentTheme.pearl)

            VStack(alignment: .leading, spacing: 14) {
                SectionLabel(title: "Most skipped this week", symbol: "arrow.uturn.down")

                if let skipped, let habit {
                    HStack(spacing: 12) {
                        IconTile(symbol: habit.goal?.iconName ?? "circle", size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(habit.title)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(OnePercentTheme.pearl)
                            Text("Missed \(skipped.misses)× · usually around \(TimeSlot.label(habit.timeSlot))")
                                .font(.system(size: 12))
                                .monospacedDigit()
                                .foregroundStyle(OnePercentTheme.silver)
                        }
                    }

                    let target = suggestedSlot(for: habit.timeSlot)
                    VStack(spacing: 8) {
                        fixButton(
                            title: appliedFix == .shrunk ? "Shrunk to \(habit.title)" : "Shrink to 2 min",
                            detail: appliedFix == .shrunk ? "Your daily step is now the 2-minute version." : habit.twoMinuteFallback,
                            symbol: "arrow.down.right.and.arrow.up.left",
                            isApplied: appliedFix == .shrunk
                        ) {
                            HabitActions.shrinkToTwoMinutes(habit, in: context)
                            appliedFix = .shrunk
                        }
                        fixButton(
                            title: appliedFix == .moved(target) ? "Moved to \(TimeSlot.label(target))" : "Move to \(TimeSlot.label(target))",
                            detail: "Reminders follow the new time.",
                            symbol: "clock.arrow.circlepath",
                            isApplied: appliedFix == .moved(target)
                        ) {
                            HabitActions.move(habit, toMinutes: target, in: context)
                            appliedFix = .moved(target)
                        }
                    }
                    .disabled(appliedFix != nil)
                } else {
                    Text("Every habit got a vote or a protected day. Keep the system exactly as it is.")
                        .font(.system(size: 15))
                        .foregroundStyle(OnePercentTheme.pearl.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.top, 14)
    }

    private func fixButton(title: String, detail: String, symbol: String, isApplied: Bool,
                           action: @escaping () -> Void) -> some View {
        Button {
            HapticsEngine.shared.checkIn()
            withAnimation(OnePercentMotion.checkIn, action)
        } label: {
            HStack(spacing: 12) {
                IconTile(symbol: isApplied ? "checkmark" : symbol, size: 30, filled: isApplied)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.pearl)
                        .lineLimit(1)
                    Text(detail)
                        .font(.system(size: 12))
                        .foregroundStyle(OnePercentTheme.silver)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 56)
            .obsidianGlass(RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous))
        }
        .buttonStyle(PressableStyle(pressedScale: 0.98))
    }

    private func paceCard(engine: MomentumEngine) -> some View {
        let count = goals.count
        let months = engine.projectedCompletionMonths
        let onTrack = months <= MomentumEngine.journeyMonths
        let goalsText = count == 1 ? "your goal" : "all \(count) goals"

        return VStack(alignment: .leading, spacing: 20) {
            Text(onTrack ? "On track." : "Smaller steps.")
                .font(.system(size: 34, weight: .regular, design: .serif))
                .foregroundStyle(OnePercentTheme.pearl)

            Text(count == 0
                 ? "Add a goal to start forecasting."
                 : onTrack
                    ? "At this pace, you stay on track for \(goalsText), in about \(months) months."
                    : "At this pace, \(goalsText) take \(months) months. Lean on the 2-minute versions to close the gap.")
                .font(.system(size: 16))
                .foregroundStyle(OnePercentTheme.pearl.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)

            StatStrip(items: [
                ("\(engine.currentStreak)", "Day streak"),
                ("\(engine.dayNumber)", "Day"),
                ("\(months) mo", "To every goal")
            ], valueSize: 20)

            Spacer(minLength: 0)
        }
        .padding(.top, 14)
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
