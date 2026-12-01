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
        let next = ordered.first { $0.kind(on: key)?.isVote != true } ?? ordered.first
        return ReminderScheduler.Plan(
            isEnabled: profile.remindersEnabled,
            morningMinutes: profile.morningReminderMinutes,
            eveningMinutes: profile.eveningReminderMinutes,
            dayNumber: engine.dayNumber,
            votesToday: engine.votesToday,
            isTodayWon: engine.isTodayWon,
            firstStep: next.map { "\($0.anchorCue): \($0.title)" },
            identity: next?.goal.map { "a \($0.identityLabel)" }
        )
    }
}

/// Reminder settings after onboarding: turn them on or off and move the times.
struct ReminderSettingsSheet: View {
    @Bindable var profile: UserProfile

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Reminders")
                .font(.opTitle)
                .foregroundStyle(OnePercentTheme.pearl)

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    IconTile(symbol: "bell", size: 30)
                    Toggle("Daily reminders", isOn: Binding(
                        get: { profile.remindersEnabled },
                        set: { setEnabled($0) }
                    ))
                    .font(.opRowTitle)
                    .tint(OnePercentTheme.silver)
                }
                .frame(minHeight: 54)
                Rectangle().fill(OnePercentTheme.divider).frame(height: 1).padding(.leading, 42)
                timeRow("Morning cue", symbol: "sunrise", minutes: $profile.morningReminderMinutes)
                Rectangle().fill(OnePercentTheme.divider).frame(height: 1).padding(.leading, 42)
                timeRow("Streak guard", symbol: "shield.lefthalf.filled", minutes: $profile.eveningReminderMinutes)
            }
            .padding(.horizontal, 12)
            .obsidianCard()
            .foregroundStyle(OnePercentTheme.pearl)

            if let message {
                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(OnePercentTheme.silver)
            }

            Button("Done") {
                HabitActions.save(context)
                dismiss()
            }
            .buttonStyle(.pearl)
        }
        .padding(20)
        .presentationDetents([.height(380)])
        .presentationBackground(OnePercentTheme.raised)
        .presentationCornerRadius(24)
        .preferredColorScheme(.dark)
    }

    private func setEnabled(_ isOn: Bool) {
        guard isOn else {
            profile.remindersEnabled = false
            HabitActions.save(context)
            return
        }
        Task {
            let granted = await ReminderScheduler.requestAuthorization()
            profile.remindersEnabled = granted
            message = granted ? nil : "Notifications are off for 1%. Turn them on in Settings, then try again."
            HabitActions.save(context)
        }
    }

    private func timeRow(_ title: String, symbol: String, minutes: Binding<Int>) -> some View {
        HStack(spacing: 12) {
            IconTile(symbol: symbol, size: 30)
            Text(title).font(.opRowTitle)
            Spacer()
            DatePicker(
                title,
                selection: Binding(
                    get: { TimeSlot.date(for: minutes.wrappedValue) },
                    set: { minutes.wrappedValue = TimeSlot.minutes(from: $0) }
                ),
                displayedComponents: .hourAndMinute
            )
            .labelsHidden()
        }
        .frame(minHeight: 54)
        .opacity(profile.remindersEnabled ? 1 : 0.45)
        .disabled(!profile.remindersEnabled)
    }
}
