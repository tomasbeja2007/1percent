#if DEBUG
import Foundation
import SwiftData

/// Debug-only launch arguments for previews, screenshots and quick testing.
/// Never compiled into release builds.
///
///     -demo                       in-memory store with 14 days of example history
///     -tab today|goals|year       open on a tab
///     -screen focus|setup|review|settings|goal|milestone
///     -onboarding <step>          start onboarding at a step (0...16) with example answers
enum DebugLaunch {
    private static let arguments = ProcessInfo.processInfo.arguments

    private static func value(after flag: String) -> String? {
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    static var isDemo: Bool { arguments.contains("-demo") }
    static var tab: AppTab? { value(after: "-tab").flatMap(AppTab.init(rawValue:)) }
    static var screen: String? { value(after: "-screen") }
    static var onboardingStep: OnboardingStep? {
        value(after: "-onboarding").flatMap(Int.init).flatMap(OnboardingStep.init(rawValue:))
    }

    static func inMemoryContainer() -> ModelContainer? {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return try? ModelContainer(for: UserProfile.self, Goal.self, Habit.self, HabitLog.self,
                                   configurations: configuration)
    }

    /// Example answers for starting onboarding part-way through.
    static func sampleOnboarding() -> OnboardingState {
        let state = OnboardingState()
        state.name = "Alex"
        state.ageRange = "25–34"
        state.historyChoice = "2–3 years"
        state.blockers = [Blocker.allOrNothing.rawValue, Blocker.lowEnergy.rawValue]
        for preset in GoalPreset.all.prefix(4) { state.toggle(preset) }
        if (onboardingStep?.rawValue ?? 0) > OnboardingStep.identity.rawValue {
            for index in state.drafts.indices { state.drafts[index].identityClaimed = true }
        }
        return state
    }

    /// Fourteen days of believable history: mostly full votes, some 2-minute
    /// votes, one grace day, one habit missed yesterday, today half done.
    static func seedDemo(in context: ModelContext) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let start = calendar.date(byAdding: .day, value: -13, to: today) ?? today

        let profile = UserProfile(name: "Alex", ageRange: "25–34", startDate: start)
        profile.celebratedMilestones = MomentumEngine.MilestoneKind.allCases.map(\.title)
        profile.signatureData = try? JSONEncoder().encode([[
            CGPoint(x: 20, y: 70), CGPoint(x: 50, y: 30), CGPoint(x: 80, y: 80), CGPoint(x: 110, y: 40),
            CGPoint(x: 150, y: 75), CGPoint(x: 190, y: 35), CGPoint(x: 230, y: 70)
        ]])
        context.insert(profile)

        let rows: [(GoalPreset, String, Int, Int?)] = [
            (GoalPreset.all[0], "Run 10 minutes", 6 * 60 + 30, nil),
            (GoalPreset.all[1], "Read 10 pages", 8 * 60, nil),
            (GoalPreset.all[2], "Ship one feature", 10 * 60, 25),
            (GoalPreset.all[3], "Log daily spending", 21 * 60 + 30, nil)
        ]

        for (order, row) in rows.enumerated() {
            let (preset, title, slot, timer) = row
            let goal = Goal(title: preset.title, identityLabel: preset.identity, iconName: preset.icon,
                            targetValue: preset.target, currentValue: preset.target == 24 ? 2 : 0, sortOrder: order)
            let habit = Habit(title: title, twoMinuteFallback: preset.fallbackOptions[0],
                              anchorCue: preset.anchor, timeSlot: slot, timerSeconds: timer.map { $0 * 60 })
            context.insert(goal)
            context.insert(habit)
            habit.goal = goal

            for offset in 0..<14 {
                guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
                let isToday = offset == 13
                let isYesterday = offset == 12
                let kind: CompletionKind?
                switch (order, offset) {
                case (_, _) where isToday: kind = order < 2 ? .full : nil
                case (3, _) where isYesterday: kind = nil
                case (2, 5), (2, 9): kind = .twoMinute
                case (1, 7): kind = .grace
                case (3, 4): kind = nil
                default: kind = .full
                }
                if let kind {
                    let log = HabitLog(dateKey: DayKey.string(for: day, calendar: calendar), kind: kind)
                    context.insert(log)
                    log.habit = habit
                }
            }
        }
        try? context.save()
    }
}
#endif
