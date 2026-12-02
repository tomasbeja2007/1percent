import SwiftData
import SwiftUI

/// Tab 3, Year: no orbs here. The stats strip, a 12-month bar chart, the last
/// eight weeks as a day grid, milestones as a short list, the pace forecast
/// and the Sunday Review entry.
struct YearView: View {
    let onOpenReview: () -> Void

    @Query private var goals: [Goal]
    @State private var isShowingSettings = false

    var body: some View {
        MomentumReader { profile, engine in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header(engine: engine)

                    StatStrip(items: [
                        ("\(engine.daysWon)", "Days won"),
                        ("\(engine.votesCast)", "Votes cast"),
                        ("\(Int((engine.neverMissedTwiceRate * 100).rounded()))%", "Never missed twice")
                    ])

                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(title: "Months", symbol: "chart.bar")
                        MonthBars(stats: engine.monthlyOrbStats())
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(title: "Last 8 weeks", symbol: "square.grid.3x3")
                        WeeksGrid(engine: engine)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        let unlocked = engine.milestones.filter(\.isUnlocked).count
                        SectionLabel(title: "Milestones · \(unlocked) of \(engine.milestones.count)", symbol: "seal")
                            .padding(.bottom, 4)
                        ForEach(engine.milestones) { milestone in
                            MilestoneRow(milestone: milestone)
                        }
                    }

                    forecast(engine: engine)

                    HStack(spacing: 8) {
                        Button(action: onOpenReview) {
                            Label("Sunday Review", systemImage: "calendar")
                        }
                        .buttonStyle(.glow)
                        Button {
                            HapticsEngine.shared.selection()
                            isShowingSettings = true
                        } label: {
                            Label("Settings", systemImage: "gearshape")
                        }
                        .buttonStyle(.glow)
                    }
                    .sheet(isPresented: $isShowingSettings) {
                        SettingsView(profile: profile)
                    }

                    #if DEBUG
                    NavigationLink {
                        MotionSandboxView()
                            .toolbarBackground(.hidden, for: .navigationBar)
                    } label: {
                        Text("Motion Sandbox (debug builds only)")
                            .font(.opCaption)
                            .foregroundStyle(OnePercentTheme.dim)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    #endif
                }
                .padding(.horizontal, OnePercentTheme.Spacing.screen)
                .padding(.top, 6)
                .padding(.bottom, OnePercentTheme.Spacing.dockClearance)
            }
            .scrollIndicators(.hidden)
            .hazeBackground()
        }
    }

    private func header(engine: MomentumEngine) -> some View {
        let style = Date.FormatStyle.dateTime.month(.abbreviated).year()
        let last = engine.day(offset: -1, from: engine.journeyEnd)
        return VStack(alignment: .leading, spacing: 4) {
            Text("\(engine.startDay.formatted(style)) – \(last.formatted(style)) · Day \(engine.dayNumber)")
                .eyebrowStyle()
                .monospacedDigit()
                .frame(height: 30)
            Text("Your year")
                .font(.opDisplay)
                .foregroundStyle(OnePercentTheme.pearl)
        }
    }

    private func forecast(engine: MomentumEngine) -> some View {
        let count = goals.count
        let months = engine.projectedCompletionMonths
        let goalsText = count == 1 ? "your goal" : "all \(count) goals"

        return HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(OnePercentTheme.pearl)
            Text(count == 0 ? "Add a goal to see your pace." : "At this pace, you’ll reach \(goalsText) in \(months) months.")
                .font(.system(size: 13))
                .monospacedDigit()
                .foregroundStyle(OnePercentTheme.pearl)
                .contentTransition(.numericText(value: Double(months)))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        .obsidianGlass(RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous))
        .animation(OnePercentMotion.checkIn, value: months)
    }
}

/// Twelve bars, one per month of the journey: past months by win rate, the
/// current month by days won so far over its length.
private struct MonthBars: View {
    let stats: [MomentumEngine.MonthOrbStat]

    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(stats) { stat in
                let isCurrent = stat.state == .current
                let value: Double = switch stat.state {
                case .past: stat.winRate
                case .current: Double(stat.daysWon) / Double(max(1, stat.daysInMonth))
                case .upcoming: 0
                }

                VStack(spacing: 5) {
                    Text(stat.state == .upcoming || stat.trackedDays == 0 ? " " : "\(stat.daysWon)")
                        .font(.system(size: 9, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(isCurrent ? OnePercentTheme.pearl : OnePercentTheme.silver)
                    GeometryReader { proxy in
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(isCurrent ? OnePercentTheme.pearl
                                                : (stat.state == .past ? OnePercentTheme.silver.opacity(0.7) : Color.white.opacity(0.08)))
                                .frame(height: max(3, proxy.size.height * value))
                                .shadow(color: .white.opacity(isCurrent ? 0.35 : 0), radius: 5)
                        }
                    }
                    .frame(height: 64)
                    Text(stat.monthStart.formatted(.dateTime.month(.narrow)))
                        .font(.system(size: 10, weight: isCurrent ? .semibold : .regular))
                        .foregroundStyle(isCurrent ? OnePercentTheme.pearl : OnePercentTheme.dim)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(stat.monthStart.formatted(.dateTime.month(.wide))), \(stat.daysWon) days won")
            }
        }
        .animation(OnePercentMotion.checkIn, value: stats.map(\.daysWon))
    }
}

/// The last eight weeks as a grid of days, one column per week.
private struct WeeksGrid: View {
    let engine: MomentumEngine

    var body: some View {
        let thisWeek = engine.week(containing: engine.today)
        let firstDay = engine.day(offset: -49, from: thisWeek.first ?? engine.today)
        let weekdays = thisWeek.map { $0.formatted(.dateTime.weekday(.narrow)) }

        HStack(alignment: .top, spacing: 6) {
            VStack(spacing: 4) {
                ForEach(Array(weekdays.enumerated()), id: \.offset) { index, letter in
                    Text(index % 2 == 0 ? letter : " ")
                        .font(.system(size: 9))
                        .foregroundStyle(OnePercentTheme.dim)
                        .frame(height: 14)
                }
            }
            ForEach(0..<8, id: \.self) { week in
                VStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { weekday in
                        let day = engine.day(offset: week * 7 + weekday, from: firstDay)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(fill(for: day))
                            .frame(height: 14)
                            .overlay {
                                if engine.calendar.isDate(day, inSameDayAs: engine.today) {
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .strokeBorder(OnePercentTheme.pearl.opacity(0.75), lineWidth: 1)
                                }
                            }
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Last eight weeks, \(engine.daysWon) days won")
    }

    private func fill(for day: Date) -> Color {
        guard day >= engine.startDay, day <= engine.today else { return Color.white.opacity(0.03) }
        let progress = engine.progress(on: day)
        if progress >= 1 { return OnePercentTheme.pearl }
        if progress > 0 { return OnePercentTheme.pearl.opacity(0.18 + 0.4 * progress) }
        return Color.white.opacity(0.07)
    }
}

private struct MilestoneRow: View {
    let milestone: MomentumEngine.Milestone

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: milestone.isUnlocked ? milestone.kind.symbol : "lock.fill", size: 30, filled: milestone.isUnlocked)
            Text(milestone.kind.title)
                .font(.opRowTitle)
                .foregroundStyle(milestone.isUnlocked ? OnePercentTheme.pearl : OnePercentTheme.silver)
            Spacer(minLength: 8)
            if milestone.isUnlocked {
                Text("Unlocked")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(OnePercentTheme.silver)
            } else {
                PearlProgressBar(progress: milestone.progress, color: OnePercentTheme.silver)
                    .frame(width: 80, height: 3)
                Text("\(milestone.current)/\(milestone.target)")
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.silver)
                    .frame(minWidth: 40, alignment: .trailing)
            }
        }
        .frame(minHeight: 44)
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

    var detail: String {
        switch self {
        case .firstStep: "Your first vote. The hardest one is done."
        case .fourteenDaySpark: "Fourteen days won. The habit is catching."
        case .thirtyDays: "Thirty days won. This is becoming who you are."
        case .hundredDays: "One hundred days won. Small steps, massive shift."
        }
    }
}
