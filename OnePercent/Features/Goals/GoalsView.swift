import SwiftData
import SwiftUI

/// Tab 2, Goals: a summary strip and every goal (max 4) as a compact row with
/// its identity, progress and daily step. All four fit on one screen.
struct GoalsView: View {
    static let maxGoals = 4

    @Query(sort: \Goal.sortOrder) private var goals: [Goal]
    @State private var editor: GoalEditorTarget?

    var body: some View {
        MomentumReader { _, engine in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header(engine: engine)

                    StatStrip(items: [
                        ("\(goals.count)", goals.count == 1 ? "Goal" : "Goals"),
                        ("\(engine.votesCast)", "Votes cast"),
                        ("\(engine.projectedCompletionMonths) mo", "At this pace")
                    ], valueSize: 20)

                    if goals.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("No goals yet")
                                .font(.opTitle)
                                .foregroundStyle(OnePercentTheme.pearl)
                            Text("Pick up to four. Each gets one daily 1% step and a 2-minute safety net.")
                                .font(.opBody)
                                .foregroundStyle(OnePercentTheme.silver)
                        }
                        .padding(.top, 8)
                    } else {
                        SectionLabel(title: "Active", count: goals.count, symbol: "flag")
                        VStack(spacing: 0) {
                            ForEach(Array(goals.enumerated()), id: \.element.id) { index, goal in
                                NavigationLink(value: goal) {
                                    GoalRow(goal: goal, engine: engine, showsDivider: index < goals.count - 1)
                                }
                                .buttonStyle(PressableStyle(pressedScale: 0.985))
                            }
                        }
                        .padding(.horizontal, 14)
                        .obsidianCard()
                    }

                    if goals.count < Self.maxGoals {
                        Button {
                            HapticsEngine.shared.selection()
                            editor = .new
                        } label: {
                            Label("Add a goal", systemImage: "plus")
                        }
                        .buttonStyle(.glow)
                    }
                }
                .padding(.horizontal, OnePercentTheme.Spacing.screen)
                .padding(.top, 6)
                .padding(.bottom, OnePercentTheme.Spacing.dockClearance)
            }
            .scrollIndicators(.hidden)
            .hazeBackground()
        }
        .sheet(item: $editor) { target in
            GoalEditorView(target: target)
        }
    }

    private func header(engine: MomentumEngine) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(goals.count) active · \(engine.daysLeftInJourney) days left")
                .eyebrowStyle()
                .monospacedDigit()
                .frame(height: 30)
            Text("Goals")
                .font(.opDisplay)
                .foregroundStyle(OnePercentTheme.pearl)
        }
    }
}

private struct GoalRow: View {
    let goal: Goal
    let engine: MomentumEngine
    let showsDivider: Bool

    var body: some View {
        let progress = goal.progress(in: engine)
        let habit = goal.sortedHabits.first

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                IconTile(symbol: goal.iconName, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(goal.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.pearl)
                        .lineLimit(1)
                    Text("Becoming a \(goal.identityLabel)")
                        .font(.system(size: 12))
                        .foregroundStyle(OnePercentTheme.silver)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(goal.progressLabel(in: engine))
                    .font(.opNumber(17))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.pearl)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.dim)
            }

            PearlProgressBar(progress: progress)
                .frame(height: 3)

            if let habit {
                HStack(spacing: 6) {
                    Text("Daily").eyebrowStyle(OnePercentTheme.dim)
                    Text("\(habit.title) · \(habit.anchorCue)")
                        .font(.system(size: 12))
                        .foregroundStyle(OnePercentTheme.pearl.opacity(0.85))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("2m: \(habit.twoMinuteFallback)")
                        .font(.system(size: 11))
                        .foregroundStyle(OnePercentTheme.silver.opacity(0.8))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .layoutPriority(-1)
                }
            }
        }
        .padding(.vertical, 13)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Rectangle().fill(OnePercentTheme.divider).frame(height: 1)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
