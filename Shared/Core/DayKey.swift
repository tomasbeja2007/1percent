import Foundation

/// Local calendar-day identifiers. Every log, streak and month is keyed by the
/// user's own calendar day ("YYYY-MM-DD" in their time zone), never by UTC,
/// so a check-in at 11:30 pm still lands on the day the user lived it.
enum DayKey {
    static func string(for date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func date(from key: String, calendar: Calendar) -> Date? {
        let fields = key.split(separator: "-").compactMap { Int($0) }
        guard fields.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: fields[0], month: fields[1], day: fields[2]))
    }

    /// ISO-style week identifier ("YYYY-Www") used to show the Sunday Review once per week.
    static func week(for date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return String(format: "%04d-W%02d", parts.yearForWeekOfYear ?? 0, parts.weekOfYear ?? 0)
    }
}

/// How a habit was handled on a given day.
enum CompletionKind: String, Codable, CaseIterable {
    /// The full daily 1% action.
    case full
    /// The 2-minute safety net. Still a vote for the identity.
    case twoMinute
    /// Explicitly recorded miss.
    case missed
    /// A protected grace day: not a vote, but not a miss either.
    case grace

    /// Counts toward votes cast, days won and streaks.
    var isVote: Bool { self == .full || self == .twoMinute }

    /// Shields the day from counting as a miss for Never Miss Twice.
    var protectsStreak: Bool { isVote || self == .grace }
}
