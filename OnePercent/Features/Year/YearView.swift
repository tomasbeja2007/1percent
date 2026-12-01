import SwiftData
import SwiftUI

/// Tab 3, Year: the 12 monthly orbs of the journey, the stats strip,
/// milestone orbs, the live pace forecast and the Sunday Review entry.
struct YearView: View {
    let onOpenReview: () -> Void

    @Query private var goals: [Goal]

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        MomentumReader { _, engine in
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Year")
                            .font(.opLargeTitle)
                            .foregroundStyle(OnePercentTheme.pearl)
                        Text("Your 12-month journey")
                            .font(.system(size: 17))
                            .foregroundStyle(OnePercentTheme.silver)
                    }

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(engine.monthlyOrbStats()) { stat in
                            MonthOrbCell(stat: stat)
                        }
                    }

                    stats(engine: engine)
                    milestones(engine: engine)
                    forecast(engine: engine)
                    reviewButton

                    #if DEBUG
                    NavigationLink {
                        MotionSandboxView()
                            .toolbarBackground(.hidden, for: .navigationBar)
                    } label: {
                        Text("Motion Sandbox (debug builds only)")
                            .font(.opCaption)
                            .foregroundStyle(OnePercentTheme.dim)
                            .frame(maxWidth: .infinity)
                    }
                    #endif
                }
                .padding(.horizontal, OnePercentTheme.Spacing.screen)
                .padding(.top, 8)
                .padding(.bottom, OnePercentTheme.Spacing.dockClearance)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func stats(engine: MomentumEngine) -> some View {
        HStack(spacing: 0) {
            StatColumn(value: "\(engine.daysWon)", label: "Days Won")
            StatColumn(value: "\(engine.votesCast)", label: "Votes Cast")
            StatColumn(value: "\(Int((engine.neverMissedTwiceRate * 100).rounded()))%", label: "Never Missed Twice")
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 8)
        .obsidianCard()
    }

    private func milestones(engine: MomentumEngine) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Milestones")
                .font(.opTitle)
                .foregroundStyle(OnePercentTheme.pearl)

            HStack(alignment: .top, spacing: 0) {
                ForEach(engine.milestones) { milestone in
                    VStack(spacing: 8) {
                        ObsidianOrbView(
                            .medallion,
                            progress: milestone.isUnlocked ? 0 : milestone.progress,
                            light: milestone.isUnlocked ? 1 : 0,
                            pearl: milestone.isUnlocked ? 1 : 0
                        ) {
                            Image(systemName: milestone.isUnlocked ? milestone.kind.symbol : "lock.fill")
                                .font(.system(size: milestone.isUnlocked ? 22 : 17, weight: .semibold))
                                .foregroundStyle(milestone.isUnlocked ? OnePercentTheme.obsidian.opacity(0.85)
                                                                      : OnePercentTheme.silver)
                                .allowsHitTesting(false)
                        }
                        Text(milestone.kind.title)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(milestone.isUnlocked ? OnePercentTheme.pearl : OnePercentTheme.silver)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(milestone.kind.title), \(milestone.isUnlocked ? "unlocked" : "\(milestone.current) of \(milestone.target)")")
                }
            }
        }
    }

    private func forecast(engine: MomentumEngine) -> some View {
        let count = goals.count
        let months = engine.projectedCompletionMonths
        let goalsText = count == 1 ? "your goal" : "all \(count) goals"

        return HStack(spacing: 12) {
            Image(systemName: "sparkles")
                .foregroundStyle(OnePercentTheme.pearl)
            Text(count == 0 ? "Add a goal to see your pace." : "At this pace, you’ll hit \(goalsText) in \(months) months.")
                .font(.system(size: 15))
                .monospacedDigit()
                .foregroundStyle(OnePercentTheme.pearl)
                .contentTransition(.numericText(value: Double(months)))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
        .obsidianGlass(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .animation(OnePercentMotion.checkIn, value: months)
    }

    private var reviewButton: some View {
        Button(action: onOpenReview) {
            HStack {
                Image(systemName: "calendar")
                Text("60-Second Sunday Review")
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.silver)
            }
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(OnePercentTheme.pearl)
            .padding(.horizontal, 16)
            .frame(height: 52)
            .obsidianGlass(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PressableStyle(pressedScale: 0.98))
    }
}

private struct MonthOrbCell: View {
    let stat: MomentumEngine.MonthOrbStat

    var body: some View {
        let isCurrent = stat.state == .current
        let isPast = stat.state == .past

        VStack(spacing: 2) {
            ObsidianOrbView(
                .monthly(totalTicks: isCurrent ? stat.daysInMonth : 0, litTicks: stat.daysWon),
                light: isCurrent ? 1 : (isPast ? stat.winRate : 0),
                pearl: isCurrent ? 1 : (isPast ? stat.winRate * 0.6 : 0)
            )
            Text(stat.monthStart.formatted(.dateTime.month(.abbreviated)))
                .font(.system(size: 16, weight: isCurrent ? .semibold : .regular))
                .foregroundStyle(isCurrent ? OnePercentTheme.pearl : OnePercentTheme.silver.opacity(isPast ? 0.9 : 0.6))
            Text(isCurrent ? "\(stat.daysWon)/\(stat.daysInMonth)" : (isPast ? "\(Int((stat.winRate * 100).rounded()))%" : " "))
                .font(.system(size: 13))
                .monospacedDigit()
                .foregroundStyle(OnePercentTheme.pearl.opacity(isCurrent ? 0.85 : 0.55))
                .contentTransition(.numericText(value: Double(stat.daysWon)))
                .animation(OnePercentMotion.checkIn, value: stat.daysWon)
        }
        .accessibilityElement(children: .combine)
    }
}

struct StatColumn: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 26, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(OnePercentTheme.pearl)
                .contentTransition(.numericText())
            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(OnePercentTheme.silver)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

extension MomentumEngine.MilestoneKind {
    var symbol: String {
        switch self {
        case .firstStep: "figure.walk"
        case .fourteenDaySpark: "sparkles"
        case .thirtyDays: "flame.fill"
        case .hundredDays: "crown.fill"
        }
    }
}
