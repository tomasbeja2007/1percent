import Foundation
import SwiftData
import WidgetKit

/// Every write to habit history goes through here, so one day never holds
/// two logs for the same habit and the store is saved right away.
enum HabitActions {
    /// Records `kind` for the day, replacing whatever was there.
    static func record(_ habit: Habit, kind: CompletionKind, on dateKey: String,
                       viaTimer: Bool = false, viaHealthKit: Bool = false, in context: ModelContext) {
        let existing = habit.logs.filter { $0.dateKey == dateKey }
        if let log = existing.first {
            log.kind = kind
            log.completedAt = kind.isVote ? .now : nil
            log.viaTimer = viaTimer
            log.viaHealthKit = viaHealthKit
            for duplicate in existing.dropFirst() { context.delete(duplicate) }
        } else {
            let log = HabitLog(dateKey: dateKey, kind: kind, completedAt: kind.isVote ? .now : nil,
                               viaTimer: viaTimer, viaHealthKit: viaHealthKit)
            context.insert(log)
            log.habit = habit
        }
        save(context)
    }

    /// Removes the day's log entirely (un-checking a habit).
    static func clear(_ habit: Habit, on dateKey: String, in context: ModelContext) {
        for log in habit.logs where log.dateKey == dateKey {
            context.delete(log)
        }
        save(context)
    }

    /// Sunday Review "Shrink to 2 min": the 2-minute version becomes the daily step.
    static func shrinkToTwoMinutes(_ habit: Habit, in context: ModelContext) {
        habit.title = habit.twoMinuteFallback
        if let seconds = habit.timerSeconds {
            habit.timerSeconds = min(seconds, 120)
        }
        save(context)
    }

    /// Sunday Review "Move to …": shifts the habit's slot in the day.
    static func move(_ habit: Habit, toMinutes minutes: Int, in context: ModelContext) {
        habit.timeSlot = TimeSlot.clamp(minutes)
        save(context)
    }

    static func setLowEnergy(_ isOn: Bool, todayKey: String, profile: UserProfile, in context: ModelContext) {
        profile.lowEnergyModeDateKey = isOn ? todayKey : nil
        save(context)
    }

    /// "Start over": removes every model so onboarding begins again.
    static func eraseAll(in context: ModelContext) {
        // Delete object by object (not a batch delete) so every @Query updates at once.
        for log in (try? context.fetch(FetchDescriptor<HabitLog>())) ?? [] { context.delete(log) }
        for habit in (try? context.fetch(FetchDescriptor<Habit>())) ?? [] { context.delete(habit) }
        for goal in (try? context.fetch(FetchDescriptor<Goal>())) ?? [] { context.delete(goal) }
        for profile in (try? context.fetch(FetchDescriptor<UserProfile>())) ?? [] { context.delete(profile) }
        save(context)
    }

    static func save(_ context: ModelContext) {
        do {
            try context.save()
        } catch {
            context.rollback()
        }
        // Home and Lock Screen widgets read the same store.
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// Minutes-after-midnight helpers for `Habit.timeSlot`.
enum TimeSlot {
    static func clamp(_ minutes: Int) -> Int { min(max(minutes, 0), 24 * 60 - 1) }

    static func date(for minutes: Int, on day: Date = .now, calendar: Calendar = .current) -> Date {
        let start = calendar.startOfDay(for: day)
        return calendar.date(byAdding: .minute, value: clamp(minutes), to: start) ?? start
    }

    static func minutes(from date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return clamp((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
    }

    /// Localised clock time, e.g. "8:00 AM" or "08:00".
    static func label(_ minutes: Int) -> String {
        date(for: minutes).formatted(date: .omitted, time: .shortened)
    }
}

/// The routine moments a habit can be stacked onto, each with a default time.
struct AnchorCue: Identifiable, Hashable {
    let title: String
    let defaultMinutes: Int
    let symbol: String

    var id: String { title }

    static let all: [AnchorCue] = [
        AnchorCue(title: "After waking up", defaultMinutes: 6 * 60 + 30, symbol: "sunrise"),
        AnchorCue(title: "After morning coffee", defaultMinutes: 8 * 60, symbol: "cup.and.saucer"),
        AnchorCue(title: "Deep work", defaultMinutes: 10 * 60, symbol: "laptopcomputer"),
        AnchorCue(title: "After lunch", defaultMinutes: 13 * 60, symbol: "fork.knife"),
        AnchorCue(title: "After work", defaultMinutes: 18 * 60, symbol: "figure.walk"),
        AnchorCue(title: "Before bed", defaultMinutes: 21 * 60 + 30, symbol: "moon")
    ]

    static func named(_ title: String) -> AnchorCue? {
        all.first { $0.title == title }
    }
}
