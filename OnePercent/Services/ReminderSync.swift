import SwiftUI

/// Keeps the scheduled reminders in step with the day: whenever votes, the
/// reminder times or the habits change, the next 7 days are rescheduled.
struct ReminderSync: View {
    let profile: UserProfile
    let engine: MomentumEngine
    let habits: [Habit]

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task(id: plan) {
                await ReminderScheduler.reschedule(plan)
            }
    }

    private var plan: ReminderScheduler.Plan {
        let key = engine.todayKey
        let ordered = habits.sorted { $0.timeSlot < $1.timeSlot }
        let first = ordered.first
        let next = ordered.first { $0.kind(on: key)?.isVote != true }
        return ReminderScheduler.Plan(
            isEnabled: profile.remindersEnabled,
            morningMinutes: profile.morningReminderMinutes,
            eveningMinutes: profile.eveningReminderMinutes,
            dayNumber: engine.dayNumber,
            votesToday: engine.votesToday,
            isTodayWon: engine.isTodayWon,
            firstStep: first.map { "\($0.anchorCue): \($0.title)" },
            identity: first?.goal.map { "a \($0.identityLabel)" },
            nextStepToday: next.map { "\($0.anchorCue): \($0.title)" },
            nextIdentityToday: next?.goal.map { "a \($0.identityLabel)" }
        )
    }
}
