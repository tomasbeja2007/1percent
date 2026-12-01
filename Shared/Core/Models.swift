import Foundation

public enum PromiseStatus: String, Codable, Sendable {
    case active
    case paused
    case archived
}

public enum Variant: String, Codable, Sendable {
    case full
    case tiny
}

/// Weekly schedule. Weekdays use 1 = Sunday … 7 = Saturday.
public struct Schedule: Codable, Hashable, Sendable {
    public var weekdays: Set<Int>

    public init(weekdays: Set<Int>) {
        self.weekdays = weekdays.filter { (1...7).contains($0) }
    }

    public static let daily = Schedule(weekdays: Set(1...7))
    public static let weekdaysOnly = Schedule(weekdays: [2, 3, 4, 5, 6])

    public var isDaily: Bool { weekdays.count == 7 }
    public var isWeekdaysOnly: Bool { weekdays == [2, 3, 4, 5, 6] }
    public var isWeekendsOnly: Bool { weekdays == [1, 7] }
    public var isEmpty: Bool { weekdays.isEmpty }

    public func includes(_ day: DayKey) -> Bool { weekdays.contains(day.weekday) }
}

public struct ReminderTime: Codable, Hashable, Sendable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = max(0, min(23, hour))
        self.minute = max(0, min(59, minute))
    }
}

/// One stretch of a promise's life. Editing, pausing or archiving starts a new
/// term on that day, so earlier days keep the text and schedule they really had.
public struct PromiseTerm: Codable, Hashable, Sendable {
    public var from: DayKey
    public var identity: String
    public var full: String
    public var tiny: String
    public var schedule: Schedule
    public var status: PromiseStatus

    public init(from: DayKey, identity: String, full: String, tiny: String, schedule: Schedule, status: PromiseStatus = .active) {
        self.from = from
        self.identity = identity
        self.full = full
        self.tiny = tiny
        self.schedule = schedule
        self.status = status
    }
}

public struct Promise: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let createdDay: DayKey
    public private(set) var terms: [PromiseTerm]
    public var reminder: ReminderTime?
    public var sortOrder: Int
    /// Last local change, for last-write-wins sync. Nil in files from v1.
    public var modifiedAt: Date?

    public init(
        id: UUID = UUID(),
        createdDay: DayKey,
        identity: String,
        full: String,
        tiny: String,
        schedule: Schedule = .daily,
        reminder: ReminderTime? = nil,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.createdDay = createdDay
        self.terms = [PromiseTerm(from: createdDay, identity: identity, full: full, tiny: tiny, schedule: schedule)]
        self.reminder = reminder
        self.sortOrder = sortOrder
    }

    public var current: PromiseTerm { terms[terms.count - 1] }
    public var identity: String { current.identity }
    public var full: String { current.full }
    public var tiny: String { current.tiny }
    public var schedule: Schedule { current.schedule }
    public var status: PromiseStatus { current.status }

    /// The term in force on `day`, or nil before the promise existed.
    public func term(on day: DayKey) -> PromiseTerm? {
        guard day >= createdDay else { return nil }
        return terms.last(where: { $0.from <= day }) ?? terms.first
    }

    public func isScheduled(on day: DayKey) -> Bool {
        guard let term = term(on: day) else { return false }
        return term.status == .active && term.schedule.includes(day)
    }

    /// Applies a change starting on `day`. Earlier days are untouched.
    public mutating func revise(on day: DayKey, _ change: (inout PromiseTerm) -> Void) {
        var next = current
        change(&next)
        let effective = max(day, current.from)
        next.from = effective
        if current.from == effective {
            terms[terms.count - 1] = next
        } else {
            terms.append(next)
        }
        // Collapse a revision that changed nothing.
        if terms.count >= 2 {
            let last = terms[terms.count - 1]
            let previous = terms[terms.count - 2]
            if last.identity == previous.identity, last.full == previous.full, last.tiny == previous.tiny,
               last.schedule == previous.schedule, last.status == previous.status {
                terms.removeLast()
            }
        }
    }
}

public struct Completion: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let promiseID: UUID
    public let day: DayKey
    public let variant: Variant
    /// The exact action text the user saw and did, frozen at the moment it was kept.
    public let actionText: String
    public let recordedAt: Date

    public init(id: UUID = UUID(), promiseID: UUID, day: DayKey, variant: Variant, actionText: String, recordedAt: Date) {
        self.id = id
        self.promiseID = promiseID
        self.day = day
        self.variant = variant
        self.actionText = actionText
        self.recordedAt = recordedAt
    }

    /// Stable identity for sync: one record per promise per local date.
    public var recordKey: String { Completion.recordKey(promiseID: promiseID, day: day) }

    public static func recordKey(promiseID: UUID, day: DayKey) -> String { "\(promiseID.uuidString)|\(day)" }
}

/// Settings belong to this device and are never synced.
public struct AppSettings: Codable, Hashable, Sendable {
    public var haptics: Bool = true
    public var remindersEnabled: Bool = false
    public var allowFiveActive: Bool = false
    public var iCloudSync: Bool = false
    public var liveActivity: Bool = true

    public init(haptics: Bool = true, remindersEnabled: Bool = false, allowFiveActive: Bool = false,
                iCloudSync: Bool = false, liveActivity: Bool = true) {
        self.haptics = haptics
        self.remindersEnabled = remindersEnabled
        self.allowFiveActive = allowFiveActive
        self.iCloudSync = iCloudSync
        self.liveActivity = liveActivity
    }

    private enum CodingKeys: String, CodingKey { case haptics, remindersEnabled, allowFiveActive, iCloudSync, liveActivity }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        haptics = try c.decodeIfPresent(Bool.self, forKey: .haptics) ?? true
        remindersEnabled = try c.decodeIfPresent(Bool.self, forKey: .remindersEnabled) ?? false
        allowFiveActive = try c.decodeIfPresent(Bool.self, forKey: .allowFiveActive) ?? false
        iCloudSync = try c.decodeIfPresent(Bool.self, forKey: .iCloudSync) ?? false
        liveActivity = try c.decodeIfPresent(Bool.self, forKey: .liveActivity) ?? true
    }
}

/// A suggested identity with its full and tiny promise.
public struct IdentityPreset: Identifiable, Hashable, Sendable {
    public var id: String { identity }
    public let identity: String
    public let full: String
    public let tiny: String

    public static let all: [IdentityPreset] = [
        IdentityPreset(identity: "Someone who moves every day", full: "Walk for 15 minutes", tiny: "Walk for one minute"),
        IdentityPreset(identity: "Someone who makes time to read", full: "Read 10 pages", tiny: "Read one page"),
        IdentityPreset(identity: "Someone who feels more present", full: "Journal for five minutes", tiny: "Write one sentence"),
    ]
}
