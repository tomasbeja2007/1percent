import Foundation
import SwiftData

/// First-launch content until the onboarding flow (Phase 3) creates the user's
/// own goals: the four example goals from the design, fully editable and
/// deletable from the Goals tab. Day 1 is the day of first launch.
enum StarterContent {
    static func seedIfNeeded(in context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<UserProfile>())) ?? 0
        guard existing == 0 else { return }

        context.insert(UserProfile(startDate: .now))

        let starters: [(goal: Goal, habit: Habit)] = [
            (Goal(title: "Marathon", identityLabel: "Runner", iconName: "figure.run", sortOrder: 0),
             Habit(title: "Run 10 minutes", twoMinuteFallback: "Put on shoes + walk 2 min",
                   anchorCue: "After waking up", timeSlot: 6 * 60 + 30)),
            (Goal(title: "24 Books", identityLabel: "Reader", iconName: "book",
                  targetValue: 24, sortOrder: 1),
             Habit(title: "Read 10 pages", twoMinuteFallback: "Read 1 page",
                   anchorCue: "After morning coffee", timeSlot: 8 * 60)),
            (Goal(title: "Launch App", identityLabel: "Builder", iconName: "sparkles", sortOrder: 2),
             Habit(title: "Ship one feature", twoMinuteFallback: "Write 1 line of code",
                   anchorCue: "Deep work", timeSlot: 10 * 60, timerSeconds: 25 * 60)),
            (Goal(title: "Save $10k", identityLabel: "Saver", iconName: "dollarsign",
                  targetValue: 10_000, sortOrder: 3),
             Habit(title: "Log daily spending", twoMinuteFallback: "Open budget app",
                   anchorCue: "Before bed", timeSlot: 21 * 60 + 30))
        ]

        for starter in starters {
            context.insert(starter.goal)
            context.insert(starter.habit)
            starter.habit.goal = starter.goal
        }
        HabitActions.save(context)
    }
}
