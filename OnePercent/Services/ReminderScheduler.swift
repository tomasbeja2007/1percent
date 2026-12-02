import Foundation
import UserNotifications

/// Local notifications for 1%: a morning cue and an evening streak guard for
/// the next 7 days, plus the trial-ending reminder. Rescheduled whenever the
/// day's votes change, so a won day never gets a streak-guard nudge.
enum ReminderScheduler {
    /// Everything the schedule depends on, as plain values.
    struct Plan: Equatable {
        var isEnabled: Bool
        var morningMinutes: Int
        var eveningMinutes: Int
        var dayNumber: Int
        var votesToday: Int
        var isTodayWon: Bool
        /// The day's first step, e.g. "After waking up: Run 10 minutes", with its identity.
        var firstStep: String?
        var identity: String?
        /// Today's next undone step and identity, for today's morning cue.
        var nextStepToday: String?
        var nextIdentityToday: String?
    }

    private static let days = 7
    private static let trialID = "onepercent.trial-ending"
    private static var dailyIDs: [String] {
        (0..<days).flatMap { ["onepercent.morning.\($0)", "onepercent.guard.\($0)"] }
    }

    static func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    static func isAuthorized() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    static func reschedule(_ plan: Plan, now: Date = .now, calendar: Calendar = .current) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: dailyIDs)
        guard plan.isEnabled, await isAuthorized() else { return }

        let today = calendar.startOfDay(for: now)
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let dayNumber = plan.dayNumber + offset

            let morning = TimeSlot.date(for: plan.morningMinutes, on: day, calendar: calendar)
            if morning > now && !(offset == 0 && plan.votesToday > 0) {
                let content = UNMutableNotificationContent()
                content.title = "Day \(dayNumber) · 1%"
                let step = offset == 0 ? (plan.nextStepToday ?? plan.firstStep) : plan.firstStep
                let identity = offset == 0 ? (plan.nextIdentityToday ?? plan.identity) : plan.identity
                if let step, let identity {
                    content.body = "\(step). Cast your first vote for \(identity)."
                } else {
                    content.body = "One small step today. Cast your first vote."
                }
                content.sound = .default
                await add("onepercent.morning.\(offset)", content, at: morning, calendar: calendar)
            }

            let evening = TimeSlot.date(for: plan.eveningMinutes, on: day, calendar: calendar)
            if evening > now && !(offset == 0 && plan.isTodayWon) {
                let content = UNMutableNotificationContent()
                content.title = "Streak guard"
                content.body = "Still time before midnight. A 2-minute version counts as a vote."
                content.sound = .default
                await add("onepercent.guard.\(offset)", content, at: evening, calendar: calendar)
            }
        }
    }

    /// Paywall promise: a reminder two days before a free trial converts.
    static func scheduleTrialReminder(trialDays: Int, now: Date = .now, calendar: Calendar = .current) async {
        guard trialDays > 2, await isAuthorized(),
              let date = calendar.date(byAdding: .day, value: trialDays - 2, to: now) else { return }
        let content = UNMutableNotificationContent()
        content.title = "Your 1% trial ends in 2 days"
        content.body = "Keep your system, or cancel in Settings with one tap. No surprises."
        content.sound = .default
        await add(trialID, content, at: date, calendar: calendar)
    }

    private static func add(_ id: String, _ content: UNMutableNotificationContent, at date: Date, calendar: Calendar) async {
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
