import Foundation

// MARK: Merge

extension Ledger {
    /// Folds another copy of the ledger (from iCloud or a backup file) into
    /// this one. Last write wins per record, keyed by stable IDs:
    /// - promises by id, using `modifiedAt`;
    /// - completions by promise + local date, using `recordedAt`, with
    ///   removals carried as dated tombstones so an Undo also syncs.
    /// Award history is re-derived from the merged log, and anything earned
    /// elsewhere is treated as already announced: no celebration on arrival.
    /// Device settings are never touched.
    public mutating func merge(_ remote: Ledger) {
        // Promises.
        for theirs in remote.promises {
            if let index = promises.firstIndex(where: { $0.id == theirs.id }) {
                let mine = promises[index]
                if (theirs.modifiedAt ?? .distantPast) > (mine.modifiedAt ?? .distantPast) {
                    promises[index] = theirs
                }
            } else {
                promises.append(theirs)
            }
        }

        // Completions and their tombstones.
        enum Entry { case kept(Completion), removed(Date) }
        func stamp(_ entry: Entry) -> Date {
            switch entry {
            case .kept(let completion): return completion.recordedAt
            case .removed(let date): return date
            }
        }
        func entries(of ledger: Ledger) -> [String: Entry] {
            var result: [String: Entry] = [:]
            for (key, date) in ledger.removedCompletions { result[key] = .removed(date) }
            for completion in ledger.completions {
                let key = completion.recordKey
                if let existing = result[key], stamp(existing) >= completion.recordedAt { continue }
                result[key] = .kept(completion)
            }
            return result
        }
        var merged = entries(of: self)
        for (key, theirs) in entries(of: remote) {
            if let mine = merged[key], stamp(mine) >= stamp(theirs) { continue }
            merged[key] = theirs
        }
        var nextCompletions: [Completion] = []
        var nextRemoved: [String: Date] = [:]
        for (key, entry) in merged {
            switch entry {
            case .kept(let completion): nextCompletions.append(completion)
            case .removed(let date): nextRemoved[key] = date
            }
        }
        completions = nextCompletions.sorted { $0.day != $1.day ? $0.day < $1.day : $0.recordedAt < $1.recordedAt }
        removedCompletions = nextRemoved

        onboarded = onboarded || remote.onboarded
        shownMilestones.formUnion(remote.shownMilestones)
        earlyLineShown = earlyLineShown || remote.earlyLineShown
        if note == nil, let theirs = remote.note {
            // Text travels; a photo stays on the device that took it.
            note = LaterNote(text: theirs.text, photoFileName: nil, createdDay: theirs.createdDay)
        }
        revealedAwards.formUnion(remote.revealedAwards)
        announcedAwards.formUnion(remote.announcedAwards)
        refreshAwards()
        // Awards that arrive through a merge never announce on this device.
        announcedAwards.formUnion(awards.map(\.id))
    }
}

// MARK: Key-value encoding

/// Splits a ledger into small keyed blobs for iCloud key-value storage:
/// one key per promise, one per month of completions (tombstones included),
/// and one for shared award state. Stays far below the store's 1024-key limit.
public enum SyncCodec {
    public static let prefix = "op."
    static let promisePrefix = "op.p."
    static let monthPrefix = "op.c."
    static let metaKey = "op.meta"

    struct CompletionRecord: Codable, Equatable {
        var key: String
        var completion: Completion?
        var removedAt: Date?
    }

    struct Meta: Codable, Equatable {
        var onboarded: Bool
        var announced: Set<AwardID>
        var revealed: Set<AwardID>
        var milestones: Set<Int>?
        var earlyLineShown: Bool?
        var noteText: String?
        var noteDay: DayKey?
    }

    public static func encode(_ ledger: Ledger) -> [String: Data] {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var result: [String: Data] = [:]
        for promise in ledger.promises {
            if let data = try? encoder.encode(promise) {
                result[promisePrefix + promise.id.uuidString] = data
            }
        }
        var months: [String: [CompletionRecord]] = [:]
        for completion in ledger.completions {
            months[monthKey(completion.day), default: []].append(CompletionRecord(key: completion.recordKey, completion: completion, removedAt: nil))
        }
        for (key, date) in ledger.removedCompletions {
            guard let day = day(fromRecordKey: key) else { continue }
            months[monthKey(day), default: []].append(CompletionRecord(key: key, completion: nil, removedAt: date))
        }
        for (month, records) in months {
            let sorted = records.sorted { $0.key < $1.key }
            if let data = try? encoder.encode(sorted) { result[monthPrefix + month] = data }
        }
        let meta = Meta(onboarded: ledger.onboarded, announced: ledger.announcedAwards, revealed: ledger.revealedAwards,
                        milestones: ledger.shownMilestones, earlyLineShown: ledger.earlyLineShown,
                        noteText: ledger.note?.text, noteDay: ledger.note?.createdDay)
        if let data = try? encoder.encode(meta) { result[metaKey] = data }
        return result
    }

    /// Rebuilds a (partial) ledger from stored blobs. Unreadable keys are skipped.
    public static func decode(_ values: [String: Data]) -> Ledger {
        let decoder = JSONDecoder()
        var ledger = Ledger()
        for (key, data) in values {
            if key.hasPrefix(promisePrefix) {
                if let promise = try? decoder.decode(Promise.self, from: data) { ledger.promises.append(promise) }
            } else if key.hasPrefix(monthPrefix) {
                guard let records = try? decoder.decode([CompletionRecord].self, from: data) else { continue }
                for record in records {
                    if let completion = record.completion {
                        ledger.completions.append(completion)
                    } else if let removed = record.removedAt {
                        ledger.removedCompletions[record.key] = removed
                    }
                }
            } else if key == metaKey, let meta = try? decoder.decode(Meta.self, from: data) {
                ledger.onboarded = meta.onboarded
                ledger.announcedAwards = meta.announced
                ledger.revealedAwards = meta.revealed
                ledger.shownMilestones = meta.milestones ?? []
                ledger.earlyLineShown = meta.earlyLineShown ?? false
                if let text = meta.noteText, let day = meta.noteDay {
                    ledger.note = LaterNote(text: text, photoFileName: nil, createdDay: day)
                }
            }
        }
        return ledger
    }

    static func monthKey(_ day: DayKey) -> String { String(format: "%04d-%02d", day.year, day.month) }

    static func day(fromRecordKey key: String) -> DayKey? {
        guard let bar = key.lastIndex(of: "|") else { return nil }
        return DayKey(string: String(key[key.index(after: bar)...]))
    }
}

// MARK: Backup file

public enum Backup {
    public static func data(for ledger: Ledger) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        return try encoder.encode(ledger)
    }

    public static func ledger(from data: Data) throws -> Ledger {
        try JSONDecoder().decode(Ledger.self, from: data)
    }

    public static func fileName(on day: DayKey) -> String { "One Percent Backup \(day).json" }
}
