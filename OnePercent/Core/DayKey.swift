import Foundation

/// A local calendar date with no time and no time zone attached.
///
/// Every record in One Percent is keyed by the user's local date at the moment
/// it happened. Arithmetic is done on Julian day numbers, so it is immune to
/// daylight-saving gaps, time-zone travel and leap years.
public struct DayKey: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The local date that `date` falls on in `calendar` (and its time zone).
    public init(_ date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    /// Parses `yyyy-MM-dd`.
    public init?(string: String) {
        let pieces = string.split(separator: "-").compactMap { Int($0) }
        guard pieces.count == 3, (1...12).contains(pieces[1]), (1...31).contains(pieces[2]) else { return nil }
        self.init(year: pieces[0], month: pieces[1], day: pieces[2])
    }

    // MARK: Julian day arithmetic

    public var julianDay: Int {
        let a = (14 - month) / 12
        let y = year + 4800 - a
        let m = month + 12 * a - 3
        return day + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
    }

    public init(julianDay j: Int) {
        let a = j + 32044
        let b = (4 * a + 3) / 146_097
        let c = a - 146_097 * b / 4
        let d = (4 * c + 3) / 1461
        let e = c - 1461 * d / 4
        let m = (5 * e + 2) / 153
        self.init(
            year: 100 * b + d - 4800 + m / 10,
            month: m + 3 - 12 * (m / 10),
            day: e - (153 * m + 2) / 5 + 1
        )
    }

    public func adding(days: Int) -> DayKey { DayKey(julianDay: julianDay + days) }

    /// Whole days from `self` to `other` (positive when `other` is later).
    public func days(to other: DayKey) -> Int { other.julianDay - julianDay }

    /// 1 = Sunday … 7 = Saturday, matching `Calendar.component(.weekday, …)`.
    public var weekday: Int { (julianDay + 1) % 7 + 1 }

    public var firstOfMonth: DayKey { DayKey(year: year, month: month, day: 1) }

    public func addingMonths(_ n: Int) -> DayKey {
        let index = year * 12 + (month - 1) + n
        let y = index >= 0 ? index / 12 : (index - 11) / 12
        let m = index - y * 12 + 1
        let first = DayKey(year: y, month: m, day: 1)
        return DayKey(year: y, month: m, day: min(day, first.daysInMonth))
    }

    public var daysInMonth: Int {
        let next = month == 12 ? DayKey(year: year + 1, month: 1, day: 1) : DayKey(year: year, month: month + 1, day: 1)
        return firstOfMonth.days(to: next)
    }

    public func isSameMonth(as other: DayKey) -> Bool { year == other.year && month == other.month }

    /// Start of this local date in `calendar`. On a day whose midnight does not
    /// exist (some DST transitions) Foundation returns the first valid instant.
    public func startDate(in calendar: Calendar = .current) -> Date {
        let parts = DateComponents(year: year, month: month, day: day, hour: 0, minute: 0)
        return calendar.date(from: parts) ?? Date(timeIntervalSince1970: 0)
    }

    /// A noon instant, safe to feed to date formatters regardless of DST.
    public func noonDate(in calendar: Calendar = .current) -> Date {
        let parts = DateComponents(year: year, month: month, day: day, hour: 12)
        return calendar.date(from: parts) ?? startDate(in: calendar)
    }

    // MARK: Protocols

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool { lhs.julianDay < rhs.julianDay }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let key = DayKey(string: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Bad day key \(raw)")
        }
        self = key
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }
}
