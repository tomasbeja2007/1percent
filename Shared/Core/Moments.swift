import Foundation

/// Left on the first day. Kept on this device; not shown again until a milestone.
public struct LaterNote: Codable, Equatable, Sendable {
    public var text: String
    /// File name of an optional photo stored beside the ledger.
    public var photoFileName: String?
    public var createdDay: DayKey

    public init(text: String, photoFileName: String?, createdDay: DayKey) {
        self.text = text
        self.photoFileName = photoFileName
        self.createdDay = createdDay
    }

    public var isEmpty: Bool { text.trimmed.isEmpty && photoFileName == nil }
}

/// The few quiet moments the app chooses to say something.
public enum Moments {
    public static let milestones = [30, 100, 365]
    public static let earlyAfterDays = 7

    /// The milestone screen to show on opening, if a new one has been reached.
    /// If several were passed at once (a restored backup), only the highest shows.
    public static func milestoneToShow(in ledger: Ledger) -> Int? {
        let practiced = ledger.practiceDays.count
        return milestones.filter { $0 <= practiced && !ledger.shownMilestones.contains($0) }.max()
    }

    /// Marks this milestone and every lower one as shown.
    public static func markShown(_ milestone: Int, in ledger: inout Ledger) {
        ledger.shownMilestones.formUnion(milestones.filter { $0 <= milestone })
    }

    public static func practicedLine(_ days: Int) -> String {
        days == 1 ? "You've practiced on 1 day." : "You've practiced on \(days) days."
    }

    /// "Yesterday was quiet." Only when yesterday had something scheduled,
    /// nothing was kept, today has nothing kept yet, and it hasn't been shown today.
    public static func shouldShowQuietLine(in ledger: Ledger, today: DayKey) -> Bool {
        guard ledger.quietLineDay != today else { return false }
        let yesterday = ledger.status(on: today.adding(days: -1))
        guard yesterday.scheduled > 0, yesterday.totalCompletions == 0 else { return false }
        return ledger.status(on: today).totalCompletions == 0
    }

    public static let quietLine = "Yesterday was quiet."

    /// "Early days are usually quiet." Once, after about a week of use.
    public static func shouldShowEarlyLine(in ledger: Ledger, today: DayKey) -> Bool {
        guard !ledger.earlyLineShown, let first = ledger.earliestDay else { return false }
        return first.days(to: today) >= earlyAfterDays
    }

    public static let earlyLine = "Early days are usually quiet."

    /// Days with something kept in a year, for the year grid.
    public static func keptDays(inYear year: Int, in ledger: Ledger) -> Set<DayKey> {
        Set(ledger.completions.lazy.map(\.day).filter { $0.year == year })
    }
}
