import SwiftData
import SwiftUI

/// Tab 2, Goals: every active goal (max 4) with its medallion, identity,
/// progress and daily 1% step. Tap to open Goal Detail; + adds a goal.
struct GoalsView: View {
    static let maxGoals = 4

    @Query(sort: \Goal.sortOrder) private var goals: [Goal]
    @State private var editor: GoalEditorTarget?

    var body: some View {
        MomentumReader { _, engine in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header(engine: engine)

                    ForEach(goals) { goal in
                        NavigationLink(value: goal) {
                            GoalCard(goal: goal, engine: engine)
                        }
                        .buttonStyle(PressableStyle(pressedScale: 0.98))
                    }

                    if goals.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("No goals yet")
                                .font(.opHeadline)
                                .foregroundStyle(OnePercentTheme.pearl)
                            Text("Pick up to four. Each gets one daily 1% step and a 2-minute safety net.")
                                .font(.opBody)
                                .foregroundStyle(OnePercentTheme.silver)
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .obsidianCard()
                    }
                }
                .padding(.horizontal, OnePercentTheme.Spacing.screen)
                .padding(.top, 8)
                .padding(.bottom, OnePercentTheme.Spacing.dockClearance)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(item: $editor) { target in
            GoalEditorView(target: target)
        }
    }

    private func header(engine: MomentumEngine) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Goals")
                    .font(.opLargeTitle)
                    .foregroundStyle(OnePercentTheme.pearl)
                Text("\(goals.count) active · \(engine.daysLeftInJourney) days left")
                    .font(.system(size: 17))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.silver)
            }
            Spacer()
            if goals.count < Self.maxGoals {
                Button {
                    HapticsEngine.shared.selection()
                    editor = .new
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.pearl)
                        .frame(width: 48, height: 48)
                        .obsidianGlass(Circle())
                }
                .buttonStyle(.pressable)
                .accessibilityLabel("Add goal")
            }
        }
    }
}

private struct GoalCard: View {
    let goal: Goal
    let engine: MomentumEngine

    var body: some View {
        let progress = goal.progress(in: engine)
        let habit = goal.sortedHabits.first

        VStack(spacing: 14) {
            HStack(spacing: 16) {
                ObsidianOrbView(.medallion, progress: progress, interactive: false) {
                    Image(systemName: goal.iconName)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.pearl)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(goal.title)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.pearl)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text("Identity: \(goal.identityLabel)")
                        .font(.system(size: 15))
                        .foregroundStyle(OnePercentTheme.silver)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .trailing, spacing: 8) {
                    Text(goal.progressLabel(in: engine))
                        .font(.system(size: 18, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(OnePercentTheme.pearl)
                    PearlProgressBar(progress: progress)
                        .frame(width: 84, height: 5)
                }
            }

            if let habit {
                HStack(spacing: 8) {
                    (Text("Daily 1%: ").fontWeight(.semibold) + Text("\(habit.title) · \(habit.anchorCue)"))
                        .font(.system(size: 14))
                        .foregroundStyle(OnePercentTheme.pearl.opacity(0.9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("2m fallback")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(OnePercentTheme.silver)
                        .padding(.horizontal, 10)
                        .frame(height: 24)
                        .obsidianGlass(Capsule())
                }
                .padding(.horizontal, 14)
                .frame(height: 46)
                .obsidianGlass(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(16)
        .obsidianCard()
        .contentShape(RoundedRectangle(cornerRadius: OnePercentTheme.Radius.card, style: .continuous))
    }
}

/// Thin pearl progress bar on a smoked track.
struct PearlProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.09))
                Capsule()
                    .fill(OnePercentTheme.pearl)
                    .frame(width: max(proxy.size.height, proxy.size.width * min(max(progress, 0), 1)))
                    .opacity(progress > 0 ? 1 : 0)
                    .shadow(color: .white.opacity(0.35), radius: 3)
            }
        }
        .animation(OnePercentMotion.checkIn, value: progress)
        .accessibilityHidden(true)
    }
}
