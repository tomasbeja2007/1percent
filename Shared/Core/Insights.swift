import Foundation

public struct MonthSummary: Equatable, Sendable {
    public let kept: Int
    public let tinyKept: Int
    public let practiceDays: Int
}

public struct ProgressObservation: Equatable, Sendable {
    public let promiseID: UUID
    public let text: String
    public let detail: String?
}

public enum Insights {
    public static func month(containing day: DayKey, in ledger: Ledger) -> MonthSummary {
        let inMonth = ledger.completions.filter { $0.day.isSameMonth(as: day) }
        return MonthSummary(
            kept: inMonth.count,
            tinyKept: inMonth.filter { $0.variant == .tiny }.count,
            practiceDays: Set(inMonth.map(\.day)).count
        )
    }

    /// A specific sentence computed from the log, for example
    /// "You kept “Read 10 pages” on 8 of the last 10 scheduled days."
    /// Only offered once there are enough scheduled days to say something true.
    public static func observation(in ledger: Ledger, today: DayKey, window: Int = 10, minimum: Int = 5) -> ProgressObservation? {
        var best: (promise: Promise, days: [DayKey], kept: Int, tiny: Int)?
        for promise in ledger.activePromises {
            var days: [DayKey] = []
            var cursor = today
            // Today only counts once it has been kept; an open day is not a miss.
            if promise.isScheduled(on: today), ledger.completion(for: promise.id, on: today) == nil {
                cursor = today.adding(days: -1)
            }
            while days.count < window, cursor >= promise.createdDay {
                if promise.isScheduled(on: cursor) { days.append(cursor) }
                cursor = cursor.adding(days: -1)
            }
            guard days.count >= minimum else { continue }
            let kept = days.compactMap { ledger.completion(for: promise.id, on: $0) }
            guard !kept.isEmpty else { continue }
            let tiny = kept.filter { $0.variant == .tiny }.count
            if best == nil || days.count > best!.days.count || (days.count == best!.days.count && kept.count > best!.kept) {
                best = (promise, days, kept.count, tiny)
            }
        }
        guard let best else { return nil }
        let text = "You kept “\(best.promise.full.withoutPeriod)” on \(best.kept) of the last \(best.days.count) scheduled days."
        var detail: String?
        if best.tiny == best.kept {
            detail = best.kept == 1 ? "That one was the tiny version." : "All of them were the tiny version. They count."
        } else if best.tiny == 1 {
            detail = "One of those was the tiny version."
        } else if best.tiny > 1 {
            detail = "\(Copy.numberWord(best.tiny, capitalized: true)) of those were the tiny version."
        }
        return ProgressObservation(promiseID: best.promise.id, text: text, detail: detail)
    }
}
