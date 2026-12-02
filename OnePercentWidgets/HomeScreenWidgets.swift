import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Shared pieces

/// The obsidian glass orb (the reference PNG: widgets can't run live shaders)
/// with a pearl progress ring.
struct WidgetOrb: View {
    let progress: Double
    var size: CGFloat = 78
    var label: String?

    var body: some View {
        ZStack {
            Image("orb_obsidian_unlit")
                .resizable()
                .scaledToFit()
            Circle()
                .trim(from: 0, to: max(0.001, progress))
                .stroke(OnePercentTheme.pearl, style: StrokeStyle(lineWidth: size * 0.035, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(size * 0.05)
                .opacity(progress > 0 ? 1 : 0)
            if let label {
                Text(label)
                    .font(.system(size: size * 0.22, weight: .regular, design: .serif))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.pearl)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Near-black ground with light from above, like the app.
struct WidgetGround: View {
    var body: some View {
        ZStack {
            OnePercentTheme.obsidian
            RadialGradient(colors: [Color.white.opacity(0.10), .clear],
                           center: UnitPoint(x: 0.5, y: -0.2), startRadius: 0, endRadius: 260)
        }
    }
}

/// A row that checks the habit off from the Home Screen.
struct WidgetHabitRow: View {
    let habit: WidgetHabit

    var body: some View {
        Button(intent: ToggleHabitIntent(habitID: habit.id)) {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(Color.white.opacity(habit.isDone ? 0 : 0.3), lineWidth: 1.2)
                    if habit.isDone {
                        RoundedRectangle(cornerRadius: 5, style: .continuous).fill(OnePercentTheme.pearlFill)
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(OnePercentTheme.obsidian)
                    }
                }
                .frame(width: 18, height: 18)
                VStack(alignment: .leading, spacing: 0) {
                    Text(habit.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(habit.isDone ? OnePercentTheme.silver : OnePercentTheme.pearl)
                        .lineLimit(1)
                    Text(habit.time)
                        .font(.system(size: 10))
                        .foregroundStyle(OnePercentTheme.dim)
                }
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct SetupPrompt: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("1%").font(.system(size: 14, weight: .bold)).foregroundStyle(OnePercentTheme.pearl)
            Spacer()
            Text("Open 1% to set up your daily system.")
                .font(.system(size: 12))
                .foregroundStyle(OnePercentTheme.silver)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Today (small + medium + lock screen)

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayWidget", provider: OnePercentProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetGround() }
        }
        .configurationDisplayName("Today’s 1%")
        .description("Your daily bubble and today’s habits. Check them off right here.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}

struct TodayWidgetView: View {
    let entry: OnePercentEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemSmall: small
        case .systemMedium: medium
        case .accessoryInline: inline
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        default: small
        }
    }

    @ViewBuilder
    private var small: some View {
        if !entry.hasData {
            SetupPrompt()
        } else {
            VStack(spacing: 6) {
                HStack {
                    Text("1%").font(.system(size: 12, weight: .bold))
                    Spacer()
                    Text("Day \(entry.dayNumber)").font(.system(size: 11, weight: .medium)).monospacedDigit()
                }
                .foregroundStyle(OnePercentTheme.pearl)
                WidgetOrb(progress: entry.progress, size: 86, label: "\(entry.percent)%")
                Text("\(entry.votes) of \(entry.total) votes")
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.silver)
            }
        }
    }

    @ViewBuilder
    private var medium: some View {
        if !entry.hasData {
            SetupPrompt()
        } else {
            HStack(spacing: 14) {
                VStack(spacing: 6) {
                    WidgetOrb(progress: entry.progress, size: 92, label: "\(entry.percent)%")
                    Text("Day \(entry.dayNumber)")
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(OnePercentTheme.silver)
                }
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("Today’s 1%")
                            .font(.system(size: 13, weight: .semibold, design: .serif))
                            .foregroundStyle(OnePercentTheme.pearl)
                        Spacer()
                        Label("\(entry.streak)", systemImage: "flame.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(OnePercentTheme.silver)
                    }
                    ForEach(entry.nextHabits.prefix(3)) { habit in
                        WidgetHabitRow(habit: habit)
                    }
                    if entry.habits.isEmpty {
                        Text("Add a goal in the app.")
                            .font(.system(size: 12))
                            .foregroundStyle(OnePercentTheme.silver)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var inline: some View {
        Text(entry.hasData ? "1% · Day \(entry.dayNumber) · \(entry.votes)/\(entry.total) done" : "1% · Set up today")
    }

    private var circular: some View {
        Gauge(value: entry.progress) {
            Text("1%")
        } currentValueLabel: {
            Text("\(entry.percent)")
                .monospacedDigit()
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("TODAY’S 1% · \(entry.votes)/\(entry.total)")
                .font(.system(size: 11, weight: .semibold))
                .monospacedDigit()
                .widgetAccentable()
            ForEach(entry.nextHabits.prefix(2)) { habit in
                Label {
                    Text(habit.title).lineLimit(1)
                } icon: {
                    Image(systemName: habit.isDone ? "checkmark.square.fill" : "square")
                }
                .font(.system(size: 12))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Year (large)

struct YearWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YearWidget", provider: OnePercentProvider()) { entry in
            YearWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetGround() }
        }
        .configurationDisplayName("Your Year")
        .description("Twelve months at a glance, with today’s habits.")
        .supportedFamilies([.systemLarge])
    }
}

struct YearWidgetView: View {
    let entry: OnePercentEntry

    var body: some View {
        if !entry.hasData {
            SetupPrompt()
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("YEAR · 1%")
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(1.4)
                            .foregroundStyle(OnePercentTheme.silver)
                        Text("Day \(entry.dayNumber)")
                            .font(.system(size: 24, weight: .regular, design: .serif))
                            .monospacedDigit()
                            .foregroundStyle(OnePercentTheme.pearl)
                    }
                    Spacer()
                    WidgetOrb(progress: entry.progress, size: 58, label: "\(entry.percent)%")
                }

                HStack(alignment: .bottom, spacing: 5) {
                    ForEach(Array(entry.months.enumerated()), id: \.offset) { _, month in
                        VStack(spacing: 4) {
                            GeometryReader { proxy in
                                VStack(spacing: 0) {
                                    Spacer(minLength: 0)
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(month.isCurrent ? OnePercentTheme.pearl
                                                              : (month.value > 0 ? OnePercentTheme.silver.opacity(0.7)
                                                                                 : Color.white.opacity(0.1)))
                                        .frame(height: max(3, proxy.size.height * month.value))
                                }
                            }
                            Text(month.letter)
                                .font(.system(size: 9, weight: month.isCurrent ? .semibold : .regular))
                                .foregroundStyle(month.isCurrent ? OnePercentTheme.pearl : OnePercentTheme.dim)
                        }
                    }
                }
                .frame(height: 70)

                HStack(spacing: 0) {
                    stat("\(entry.daysWon)", "Days won")
                    stat("\(entry.neverMissedTwice)%", "Never missed twice")
                    stat("\(entry.streak)", "Day streak")
                }

                VStack(alignment: .leading, spacing: 7) {
                    ForEach(entry.nextHabits.prefix(3)) { habit in
                        WidgetHabitRow(habit: habit)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(.system(size: 18, weight: .regular, design: .serif))
                .monospacedDigit()
                .foregroundStyle(OnePercentTheme.pearl)
            Text(label)
                .font(.system(size: 9))
                .foregroundStyle(OnePercentTheme.silver)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Streak (lock screen)

struct StreakWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StreakWidget", provider: OnePercentProvider()) { entry in
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 13, weight: .semibold))
                    Text("\(entry.streak)")
                        .font(.system(size: 17, weight: .semibold))
                        .monospacedDigit()
                }
            }
            .widgetAccentable()
            .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("1% Streak")
        .description("Days in a row you’ve won.")
        .supportedFamilies([.accessoryCircular])
    }
}
