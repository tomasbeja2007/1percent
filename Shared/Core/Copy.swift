import Foundation

/// Every sentence the app says about the user's day. Calm, direct, tied to
/// what actually happened. No streaks, no exclamation marks.
public enum Copy {
    public static let tagline = "A little better, every day."

    /// Days without practice after which Today offers the gentlest way back.
    public static let returningAfterDays = 3

    public static func numberWord(_ n: Int, capitalized: Bool = false) -> String {
        let words = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
        guard n >= 0, n < words.count else { return String(n) }
        let word = words[n]
        return capitalized ? word.prefix(1).uppercased() + word.dropFirst() : word
    }

    public struct TodayCopy: Equatable, Sendable {
        public let headline: String
        public let count: String?
        public let isFinal: Bool
    }

    public static func today(status: DayStatus, hasPromises: Bool, isReturning: Bool) -> TodayCopy {
        if !hasPromises {
            return TodayCopy(headline: "Start with one small thing.", count: nil, isFinal: false)
        }
        if status.scheduled == 0 {
            return TodayCopy(headline: "Nothing scheduled today.", count: nil, isFinal: false)
        }
        let count = "\(status.kept) of \(status.scheduled) kept."
        if status.kept >= status.scheduled {
            return TodayCopy(headline: "You showed up today.", count: count, isFinal: true)
        }
        if status.kept == 0 {
            if isReturning {
                return TodayCopy(headline: "Start with one small thing.", count: count, isFinal: false)
            }
            let headline = status.scheduled == 1
                ? "One promise for today."
                : "\(numberWord(status.scheduled, capitalized: true)) promises for today."
            return TodayCopy(headline: headline, count: count, isFinal: false)
        }
        let left = status.scheduled - status.kept
        let headline = left == 1 ? "One promise left today." : "\(numberWord(left, capitalized: true)) promises left today."
        return TodayCopy(headline: headline, count: count, isFinal: false)
    }

    /// True when the user has practiced before but not for several days.
    public static func isReturning(today: DayKey, lastPractice: DayKey?, keptToday: Int) -> Bool {
        guard keptToday == 0, let last = lastPractice else { return false }
        return last.days(to: today) - 1 >= returningAfterDays
    }

    /// VoiceOver line after a completion, e.g. "Read one page. Two of two promises kept."
    public static func completionAnnouncement(action: String, kept: Int, scheduled: Int) -> String {
        let noun = scheduled == 1 ? "promise" : "promises"
        return "\(action.withPeriod) \(numberWord(kept, capitalized: true)) of \(numberWord(scheduled)) \(noun) kept."
    }

    public static func tinyLink(_ tiny: String) -> String { "\(tiny.withoutPeriod) instead." }

    public static func reminderBody(full: String, tiny: String) -> String {
        "\(full.withoutPeriod). Or \(tiny.lowercasedFirst.withoutPeriod)."
    }

    public static func awardAnnouncement(_ ids: [AwardID]) -> String? {
        switch ids.count {
        case 0: return nil
        case 1: return "\(ids[0].displayName) earned"
        default: return "\(numberWord(ids.count, capitalized: true)) achievements earned"
        }
    }

    /// A single seasonal welcome line. Only appears in the first days of January;
    /// the rest of the copy reads the same on any day of the year.
    public static func seasonalWelcome(on day: DayKey) -> String? {
        guard day.month == 1, day.day <= 10 else { return nil }
        return "A new year. Begin with something small."
    }

    /// Shown when someone tries to add one more than the limit. Calm, never an error.
    public static func limitExplanation(limit: Int) -> (title: String, message: String) {
        let title = "\(numberWord(limit, capitalized: true)) active promises keeps the day clear."
        return (title, "Archive one to add another.")
    }

    public static func keptCount(_ n: Int) -> String {
        n == 1 ? "1 promise kept" : "\(n) promises kept"
    }

    /// "I make time to read" from "Someone who makes time to read".
    public static func firstPerson(_ identity: String) -> String {
        let trimmed = identity.trimmed
        let prefix = "someone who "
        guard trimmed.lowercased().hasPrefix(prefix) else { return trimmed }
        let rest = String(trimmed.dropFirst(prefix.count))
        var words = rest.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard let verb = words.first else { return trimmed }
        words[0] = firstPersonVerb(verb)
        return "I " + words.joined(separator: " ")
    }

    static func firstPersonVerb(_ verb: String) -> String {
        let lower = verb.lowercased()
        let irregular = ["is": "am", "has": "have", "does": "do", "goes": "go", "was": "was"]
        if let match = irregular[lower] { return match }
        if lower.count > 3, lower.hasSuffix("ies") { return String(lower.dropLast(3)) + "y" }
        for ending in ["sses", "shes", "ches", "xes", "zes", "oes"] where lower.hasSuffix(ending) {
            return String(lower.dropLast(2))
        }
        if lower.hasSuffix("ss") || lower.hasSuffix("us") || lower.hasSuffix("is") { return lower }
        if lower.count > 2, lower.hasSuffix("s") { return String(lower.dropLast()) }
        return lower
    }
}

extension String {
    var withoutPeriod: String {
        var value = trimmed
        while value.hasSuffix(".") { value.removeLast() }
        return value
    }

    var withPeriod: String {
        let value = trimmed
        guard let last = value.last else { return value }
        return ".!?".contains(last) ? value : value + "."
    }

    var lowercasedFirst: String {
        guard let first = first else { return self }
        // Keep acronyms and "I" as written.
        let second = dropFirst().first
        if first == "I", second == nil || second == " " { return self }
        if let second, second.isUppercase { return self }
        return first.lowercased() + dropFirst()
    }
}
