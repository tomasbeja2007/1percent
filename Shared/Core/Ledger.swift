import Foundation

public enum LedgerError: Error, Equatable, Sendable {
    case unknownPromise
    case notScheduled
    case alreadyRecorded
    case tooManyActive
    case emptyText
}

/// Summary of one local date.
public struct DayStatus: Equatable, Sendable {
    public let scheduled: Int
    public let kept: Int
    public let tinyKept: Int
    /// Completions on this date, including any for promises no longer scheduled.
    public let totalCompletions: Int

    public var fraction: Double { scheduled == 0 ? 0 : Double(kept) / Double(scheduled) }
    public var isComplete: Bool { scheduled > 0 && kept >= scheduled }

    public enum Kind: Equatable, Sendable { case unscheduled, none, partial, complete }

    public var kind: Kind {
        if scheduled == 0 { return totalCompletions > 0 ? .complete : .unscheduled }
        if kept == 0 { return .none }
        return kept >= scheduled ? .complete : .partial
    }
}

/// The whole persisted state of the app. A value type, so every operation can
/// be tried on a copy and only committed once it has been saved.
public struct Ledger: Codable, Equatable, Sendable {
    /// Default limit. Intentional: three keeps the day clear.
    public static let maxActive = 3
    /// Optional limit when "Allow up to five active promises" is on.
    public static let maxActiveExtended = 5
    public static let currentSchema = 2

    public var schema: Int = Ledger.currentSchema
    public var onboarded: Bool = false
    public var promises: [Promise] = []
    public var completions: [Completion] = []
    public var awards: [AwardRecord] = []
    /// Awards whose inline announcement has already been shown.
    public var announcedAwards: Set<AwardID> = []
    /// Awards whose detail has been opened at least once (reveal already played).
    public var revealedAwards: Set<AwardID> = []
    public var settings = AppSettings()
    /// Removed completions by record key, with the time they were removed.
    /// Lets sync tell "never recorded" from "recorded, then undone".
    public var removedCompletions: [String: Date] = [:]
    /// Something left on the first day, shown again on milestone days.
    public var note: LaterNote?
    /// Practice-day milestones whose screen has been shown.
    public var shownMilestones: Set<Int> = []
    /// The date "Yesterday was quiet." was last shown, so it appears once.
    public var quietLineDay: DayKey?
    /// "Early days are usually quiet." has been shown.
    public var earlyLineShown: Bool = false

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case schema, onboarded, promises, completions, awards, announcedAwards, revealedAwards, settings, removedCompletions
        case note, shownMilestones, quietLineDay, earlyLineShown
    }

    /// Tolerant decoding: fields added in later versions fall back to defaults.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schema = try c.decodeIfPresent(Int.self, forKey: .schema) ?? 1
        onboarded = try c.decodeIfPresent(Bool.self, forKey: .onboarded) ?? false
        promises = try c.decodeIfPresent([Promise].self, forKey: .promises) ?? []
        completions = try c.decodeIfPresent([Completion].self, forKey: .completions) ?? []
        awards = try c.decodeIfPresent([AwardRecord].self, forKey: .awards) ?? []
        announcedAwards = try c.decodeIfPresent(Set<AwardID>.self, forKey: .announcedAwards) ?? []
        revealedAwards = try c.decodeIfPresent(Set<AwardID>.self, forKey: .revealedAwards) ?? []
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
        removedCompletions = try c.decodeIfPresent([String: Date].self, forKey: .removedCompletions) ?? [:]
        note = try c.decodeIfPresent(LaterNote.self, forKey: .note)
        shownMilestones = try c.decodeIfPresent(Set<Int>.self, forKey: .shownMilestones) ?? []
        quietLineDay = try c.decodeIfPresent(DayKey.self, forKey: .quietLineDay)
        earlyLineShown = try c.decodeIfPresent(Bool.self, forKey: .earlyLineShown) ?? false
    }

    // MARK: Queries

    public func promise(_ id: UUID) -> Promise? { promises.first { $0.id == id } }

    public var activePromises: [Promise] {
        promises.filter { $0.status == .active }.sorted { $0.sortOrder < $1.sortOrder }
    }

    /// Active and paused promises, in the user's order.
    public var listedPromises: [Promise] {
        promises.filter { $0.status != .archived }.sorted { $0.sortOrder < $1.sortOrder }
    }

    public var archivedPromises: [Promise] {
        promises.filter { $0.status == .archived }.sorted { $0.sortOrder < $1.sortOrder }
    }

    public var activeLimit: Int { settings.allowFiveActive ? Ledger.maxActiveExtended : Ledger.maxActive }

    public var canActivateAnother: Bool { activePromises.count < activeLimit }

    public func scheduledPromises(on day: DayKey) -> [Promise] {
        promises.filter { $0.isScheduled(on: day) }.sorted { $0.sortOrder < $1.sortOrder }
    }

    public func completion(for promiseID: UUID, on day: DayKey) -> Completion? {
        completions.first { $0.promiseID == promiseID && $0.day == day }
    }

    public func completions(on day: DayKey) -> [Completion] {
        completions.filter { $0.day == day }.sorted { $0.recordedAt < $1.recordedAt }
    }

    public func status(on day: DayKey) -> DayStatus {
        let scheduled = scheduledPromises(on: day)
        let ids = Set(scheduled.map(\.id))
        let onDay = completions.filter { $0.day == day }
        let keptOnSchedule = onDay.filter { ids.contains($0.promiseID) }
        return DayStatus(
            scheduled: scheduled.count,
            kept: keptOnSchedule.count,
            tinyKept: keptOnSchedule.filter { $0.variant == .tiny }.count,
            totalCompletions: onDay.count
        )
    }

    public var practiceDays: Set<DayKey> { Set(completions.map(\.day)) }

    /// The most recent date before `day` with at least one completion.
    public func lastPracticeDay(before day: DayKey) -> DayKey? {
        completions.lazy.map(\.day).filter { $0 < day }.max()
    }

    public var earliestDay: DayKey? {
        let created = promises.map(\.createdDay).min()
        let kept = completions.map(\.day).min()
        switch (created, kept) {
        case let (a?, b?): return min(a, b)
        case let (a?, nil): return a
        case let (nil, b?): return b
        default: return nil
        }
    }

    public func awardRecord(_ id: AwardID) -> AwardRecord? { awards.first { $0.id == id } }

    // MARK: Promise operations

    @discardableResult
    public mutating func addPromise(
        identity: String,
        full: String,
        tiny: String,
        schedule: Schedule,
        reminder: ReminderTime?,
        on day: DayKey,
        at instant: Date = Date(),
        id: UUID = UUID()
    ) throws -> Promise {
        let full = full.trimmed, tiny = tiny.trimmed
        guard !full.isEmpty, !tiny.isEmpty else { throw LedgerError.emptyText }
        guard canActivateAnother else { throw LedgerError.tooManyActive }
        let order = (promises.map(\.sortOrder).max() ?? -1) + 1
        var promise = Promise(
            id: id, createdDay: day, identity: identity.trimmed, full: full, tiny: tiny,
            schedule: schedule, reminder: reminder, sortOrder: order
        )
        promise.modifiedAt = instant
        promises.append(promise)
        return promise
    }

    public mutating func updatePromise(
        _ id: UUID,
        identity: String,
        full: String,
        tiny: String,
        schedule: Schedule,
        reminder: ReminderTime?,
        on day: DayKey,
        at instant: Date = Date()
    ) throws {
        let full = full.trimmed, tiny = tiny.trimmed
        guard !full.isEmpty, !tiny.isEmpty else { throw LedgerError.emptyText }
        guard let index = promises.firstIndex(where: { $0.id == id }) else { throw LedgerError.unknownPromise }
        promises[index].revise(on: day) { term in
            term.identity = identity.trimmed
            term.full = full
            term.tiny = tiny
            term.schedule = schedule
        }
        promises[index].reminder = reminder
        promises[index].modifiedAt = instant
    }

    public mutating func setStatus(_ status: PromiseStatus, for id: UUID, on day: DayKey, at instant: Date = Date()) throws {
        guard let index = promises.firstIndex(where: { $0.id == id }) else { throw LedgerError.unknownPromise }
        if status == .active, promises[index].status != .active, !canActivateAnother {
            throw LedgerError.tooManyActive
        }
        promises[index].revise(on: day) { $0.status = status }
        if status == .archived {
            // Archived promises leave the user's ordered list; restoring puts them at the end.
            promises[index].sortOrder = (promises.map(\.sortOrder).max() ?? 0) + 1
        }
        promises[index].modifiedAt = instant
    }

    /// Reorders the listed (non-archived) promises.
    public mutating func moveListed(fromOffsets source: IndexSet, toOffset destination: Int, at instant: Date = Date()) {
        var ids = listedPromises.map(\.id)
        let moving = source.sorted().map { ids[$0] }
        let insertion = destination - source.filter { $0 < destination }.count
        ids.removeAll { moving.contains($0) }
        ids.insert(contentsOf: moving, at: max(0, min(insertion, ids.count)))
        for (order, id) in ids.enumerated() {
            if let index = promises.firstIndex(where: { $0.id == id }), promises[index].sortOrder != order {
                promises[index].sortOrder = order
                promises[index].modifiedAt = instant
            }
        }
    }

    // MARK: Completions

    /// Records a kept promise. A promise can be kept once per scheduled local date.
    @discardableResult
    public mutating func record(_ promiseID: UUID, variant: Variant, on day: DayKey, at instant: Date, id: UUID = UUID()) throws -> Completion {
        guard let promise = promise(promiseID), let term = promise.term(on: day) else { throw LedgerError.unknownPromise }
        guard promise.isScheduled(on: day) else { throw LedgerError.notScheduled }
        guard completion(for: promiseID, on: day) == nil else { throw LedgerError.alreadyRecorded }
        let text = variant == .full ? term.full : term.tiny
        let completion = Completion(id: id, promiseID: promiseID, day: day, variant: variant, actionText: text, recordedAt: instant)
        completions.append(completion)
        removedCompletions[completion.recordKey] = nil
        return completion
    }

    /// Removes a completion. Returns it if something was removed.
    @discardableResult
    public mutating func removeCompletion(_ completionID: UUID, at instant: Date = Date()) -> Completion? {
        guard let index = completions.firstIndex(where: { $0.id == completionID }) else { return nil }
        let removed = completions.remove(at: index)
        // Never let the tombstone predate the record it removes.
        removedCompletions[removed.recordKey] = max(instant, removed.recordedAt.addingTimeInterval(0.001))
        return removed
    }

    // MARK: Awards

    public struct AwardChange: Equatable, Sendable {
        public let gained: [AwardID]
        public let lost: [AwardID]
    }

    /// Recomputes awards from the log. Newly earned awards that have never been
    /// announced are returned in `gained`; awards no longer supported are
    /// dropped and may be announced again if genuinely re-earned later.
    @discardableResult
    public mutating func refreshAwards() -> AwardChange {
        let derived = AwardEngine.earned(from: completions)
        let before = Set(awards.map(\.id))
        awards = AwardID.allCases.compactMap { id in derived[id].map { AwardRecord(id: id, earnedDay: $0) } }
        let after = Set(derived.keys)
        let lost = before.subtracting(after)
        announcedAwards.subtract(lost)
        revealedAwards.subtract(lost)
        let gained = AwardID.allCases.filter { after.contains($0) && !announcedAwards.contains($0) }
        return AwardChange(gained: gained, lost: AwardID.allCases.filter { lost.contains($0) })
    }

    /// Marks awards as announced so reopening the app never repeats the moment.
    public mutating func markAnnounced(_ ids: [AwardID]) {
        announcedAwards.formUnion(ids)
    }

    /// For records loaded from disk: everything already earned counts as announced.
    public mutating func settleAwardsOnLoad() {
        refreshAwards()
        announcedAwards.formUnion(awards.map(\.id))
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
