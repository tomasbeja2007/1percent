import Foundation
import SwiftData

@Model
final class UserProfile {
    var name: String
    var ageRange: String
    /// Day 1 of the journey. Every counter, month orb and forecast derives from it.
    var startDate: Date
    var morningReminderMinutes: Int
    var eveningReminderMinutes: Int
    var signatureData: Data?
    /// Set to today's day key while 2m Mode is on; it switches itself off at midnight.
    var lowEnergyModeDateKey: String?
    /// Week key of the last completed Sunday Review, so it is shown once per week.
    var lastSundayReviewWeekKey: String?
    /// Onboarding answers (screens 04 and 05).
    var historyChoice: String = ""
    var blockers: [String] = []
    /// The user opted in to the morning cue and the evening streak guard.
    var remindersEnabled: Bool = false
    /// Milestones whose unlock moment has already been shown.
    var celebratedMilestones: [String] = []

    init(
        name: String = "",
        ageRange: String = "",
        startDate: Date = .now,
        morningReminderMinutes: Int = 7 * 60 + 30,
        eveningReminderMinutes: Int = 20 * 60 + 30
    ) {
        self.name = name
        self.ageRange = ageRange
        self.startDate = startDate
        self.morningReminderMinutes = morningReminderMinutes
        self.eveningReminderMinutes = eveningReminderMinutes
    }
}

@Model
final class Goal {
    @Attribute(.unique) var id: UUID
    var title: String
    var identityLabel: String
    var iconName: String
    /// Optional measurable target (e.g. 24 books). Nil goals track votes over the year.
    var targetValue: Double?
    var currentValue: Double
    var sortOrder: Int
    @Relationship(deleteRule: .cascade, inverse: \Habit.goal) var habits: [Habit] = []

    init(
        id: UUID = UUID(),
        title: String,
        identityLabel: String,
        iconName: String,
        targetValue: Double? = nil,
        currentValue: Double = 0,
        sortOrder: Int
    ) {
        self.id = id
        self.title = title
        self.identityLabel = identityLabel
        self.iconName = iconName
        self.targetValue = targetValue
        self.currentValue = currentValue
        self.sortOrder = sortOrder
    }
}

@Model
final class Habit {
    @Attribute(.unique) var id: UUID
    var title: String
    var twoMinuteFallback: String
    var anchorCue: String
    /// Minutes after local midnight; also the habit's order on Today.
    var timeSlot: Int
    var timerSeconds: Int?
    /// Apple Health auto-check link (`HealthLink` raw value); nil or 0 when off.
    var healthKitWorkoutTypeRaw: Int?
    var goal: Goal?
    @Relationship(deleteRule: .cascade, inverse: \HabitLog.habit) var logs: [HabitLog] = []

    init(
        id: UUID = UUID(),
        title: String,
        twoMinuteFallback: String,
        anchorCue: String,
        timeSlot: Int,
        timerSeconds: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.twoMinuteFallback = twoMinuteFallback
        self.anchorCue = anchorCue
        self.timeSlot = timeSlot
        self.timerSeconds = timerSeconds
    }
}

@Model
final class HabitLog {
    /// "YYYY-MM-DD" in the user's local calendar.
    var dateKey: String
    /// "full" | "twoMinute" | "missed" | "grace"
    var completionKind: String
    var completedAt: Date?
    var viaTimer: Bool
    var viaHealthKit: Bool
    var habit: Habit?

    init(dateKey: String, kind: CompletionKind, completedAt: Date? = .now,
         viaTimer: Bool = false, viaHealthKit: Bool = false) {
        self.dateKey = dateKey
        self.completionKind = kind.rawValue
        self.completedAt = completedAt
        self.viaTimer = viaTimer
        self.viaHealthKit = viaHealthKit
    }

    var kind: CompletionKind {
        get { CompletionKind(rawValue: completionKind) ?? .missed }
        set { completionKind = newValue.rawValue }
    }
}

// MARK: - Snapshots for MomentumEngine

extension Habit {
    func log(for dateKey: String) -> HabitLog? {
        logs.first { $0.dateKey == dateKey }
    }

    func kind(on dateKey: String) -> CompletionKind? {
        log(for: dateKey)?.kind
    }

    var record: HabitRecord {
        var entries: [String: CompletionKind] = [:]
        for log in logs {
            // If a day ever holds two logs, a vote outranks anything else.
            if let existing = entries[log.dateKey], existing.isVote { continue }
            entries[log.dateKey] = log.kind
        }
        return HabitRecord(
            id: id,
            title: title,
            twoMinuteFallback: twoMinuteFallback,
            goalTitle: goal?.title ?? "",
            timeSlot: timeSlot,
            timerSeconds: timerSeconds,
            entries: entries
        )
    }
}

extension Goal {
    var sortedHabits: [Habit] {
        habits.sorted { ($0.timeSlot, $0.title) < ($1.timeSlot, $1.title) }
    }

    /// Progress toward the goal (0...1): the measured target when there is one,
    /// otherwise the share of the year's planned votes already cast.
    func progress(in engine: MomentumEngine) -> Double {
        if let target = targetValue, target > 0 {
            return min(1, max(0, currentValue / target))
        }
        return engine.yearProgress(for: Set(habits.map(\.id)))
    }

    /// "2/24" for small countable targets, otherwise a percentage.
    func progressLabel(in engine: MomentumEngine) -> String {
        if let target = targetValue, target > 0, target <= 1000 {
            return "\(Int(currentValue))/\(Int(target))"
        }
        return "\(Int((progress(in: engine) * 100).rounded()))%"
    }
}
