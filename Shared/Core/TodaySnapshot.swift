import Foundation

/// A small, read-only picture of the next few days, written by the app into
/// the App Group for widgets and the Live Activity. Widgets never read the
/// ledger and never write anything.
public struct TodaySnapshot: Codable, Equatable, Sendable {
    public enum ItemState: String, Codable, Sendable {
        case open, tiny, full

        public var isKept: Bool { self != .open }
    }

    public struct Item: Codable, Equatable, Identifiable, Hashable, Sendable {
        public let id: UUID
        public let full: String
        public let tiny: String
        public let identity: String
        public let state: ItemState
        /// Optional "when" cue from the promise's reminder time.
        public let reminder: ReminderTime?

        /// What to show for this promise: the action actually recorded once kept.
        public var title: String { state == .tiny ? tiny : full }
    }

    public struct Day: Codable, Equatable, Sendable {
        public let day: DayKey
        public let items: [Item]

        public var scheduled: Int { items.count }
        public var kept: Int { items.filter { $0.state.isKept }.count }
        public var remaining: Int { scheduled - kept }
        public var fraction: Double { scheduled == 0 ? 0 : Double(kept) / Double(scheduled) }
        public var isResolved: Bool { scheduled > 0 && remaining == 0 }
    }

    public let generatedAt: Date
    public let hasPromises: Bool
    /// Today first, then the following days, so a widget stays correct
    /// through midnight even if the app is not opened.
    public let days: [Day]

    public static let empty = TodaySnapshot(generatedAt: .distantPast, hasPromises: false, days: [])

    public init(generatedAt: Date, hasPromises: Bool, days: [Day]) {
        self.generatedAt = generatedAt
        self.hasPromises = hasPromises
        self.days = days
    }

    public init(ledger: Ledger, today: DayKey, now: Date, span: Int = 8) {
        generatedAt = now
        hasPromises = !ledger.listedPromises.isEmpty
        days = (0..<max(1, span)).map { offset in
            let day = today.adding(days: offset)
            let items = ledger.scheduledPromises(on: day).map { promise -> Item in
                let term = promise.term(on: day) ?? promise.current
                let completion = ledger.completion(for: promise.id, on: day)
                let state: ItemState = completion.map { $0.variant == .full ? .full : .tiny } ?? .open
                return Item(id: promise.id, full: term.full, tiny: term.tiny, identity: term.identity, state: state, reminder: promise.reminder)
            }
            return Day(day: day, items: items)
        }
    }

    /// The day to display at `date`; an unknown future day reads as empty.
    public func day(for key: DayKey) -> Day {
        days.first { $0.day == key } ?? Day(day: key, items: [])
    }

    /// "One Percent · 1 of 2" or "Nothing scheduled."
    public static func inlineText(for day: Day, hasPromises: Bool) -> String {
        guard hasPromises, day.scheduled > 0 else { return "Nothing scheduled." }
        return "One Percent · \(day.kept) of \(day.scheduled)"
    }
}
