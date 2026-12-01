import XCTest
@testable import OnePercentCore

final class LimitTests: XCTestCase {
    let day = DayKey(year: 2026, month: 2, day: 10)

    func testThreeByDefaultFiveWhenAllowed() throws {
        var ledger = Ledger()
        for i in 0..<3 { try ledger.addPromise(identity: "", full: "A\(i)", tiny: "a", schedule: .daily, reminder: nil, on: day) }
        XCTAssertFalse(ledger.canActivateAnother)
        XCTAssertEqual(ledger.activeLimit, 3)
        ledger.settings.allowFiveActive = true
        for i in 3..<5 { try ledger.addPromise(identity: "", full: "A\(i)", tiny: "a", schedule: .daily, reminder: nil, on: day) }
        XCTAssertFalse(ledger.canActivateAnother)
        XCTAssertEqual(ledger.scheduledPromises(on: day).count, 5)
        // Turning the option off never archives anything; it only stops new ones.
        ledger.settings.allowFiveActive = false
        XCTAssertEqual(ledger.activePromises.count, 5)
        XCTAssertThrowsError(try ledger.addPromise(identity: "", full: "X", tiny: "x", schedule: .daily, reminder: nil, on: day))
        XCTAssertEqual(Copy.limitExplanation(limit: 3).title, "Three active promises keeps the day clear.")
        XCTAssertEqual(Copy.today(status: DayStatus(scheduled: 5, kept: 2, tinyKept: 0, totalCompletions: 2), hasPromises: true, isReturning: false).headline, "Three promises left today.")
    }

    func testTolerantDecodingOfOlderFiles() throws {
        let v1 = #"{"schema":1,"onboarded":true,"promises":[],"completions":[],"awards":[],"announcedAwards":[],"revealedAwards":[],"settings":{"haptics":false,"remindersEnabled":true}}"#
        let ledger = try JSONDecoder().decode(Ledger.self, from: Data(v1.utf8))
        XCTAssertTrue(ledger.onboarded)
        XCTAssertFalse(ledger.settings.haptics)
        XCTAssertFalse(ledger.settings.iCloudSync)
        XCTAssertTrue(ledger.settings.liveActivity)
        XCTAssertEqual(ledger.removedCompletions, [:])
    }
}

final class SyncTests: XCTestCase {
    let day = DayKey(year: 2026, month: 3, day: 2)
    func t(_ s: Double) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + s) }

    /// Two devices that share a promise.
    func pair() throws -> (Ledger, Ledger, UUID) {
        var a = Ledger()
        a.onboarded = true
        let p = try a.addPromise(identity: "", full: "Read 10 pages", tiny: "Read one page", schedule: .daily, reminder: nil, on: day, at: t(0))
        return (a, a, p.id)
    }

    func testCompletionsFromBothDevicesUnion() throws {
        var (a, b, id) = try pair()
        try a.record(id, variant: .full, on: day, at: t(10))
        try b.record(id, variant: .tiny, on: day.adding(days: 1), at: t(20))
        a.merge(b)
        XCTAssertEqual(a.completions.count, 2)
        XCTAssertEqual(a.awardRecord(.smallSpark)?.earnedDay, day.adding(days: 1))
        XCTAssertTrue(a.announcedAwards.contains(.smallSpark), "awards arriving by sync never announce")
    }

    func testSameDayConflictLastWriteWins() throws {
        var (a, b, id) = try pair()
        try a.record(id, variant: .full, on: day, at: t(10))
        try b.record(id, variant: .tiny, on: day, at: t(30))
        a.merge(b)
        b.merge(a)
        XCTAssertEqual(a.completions.count, 1)
        XCTAssertEqual(a.completions.first?.variant, .tiny)
        XCTAssertEqual(a, b, "both devices converge")
    }

    func testUndoSyncsAsTombstone() throws {
        var (a, b, id) = try pair()
        let c = try a.record(id, variant: .full, on: day, at: t(10))
        b.merge(a)
        XCTAssertEqual(b.completions.count, 1)
        a.removeCompletion(c.id, at: t(20))
        b.merge(a)
        XCTAssertTrue(b.completions.isEmpty)
        // A newer record on the same day beats the older tombstone.
        try b.record(id, variant: .tiny, on: day, at: t(40))
        a.merge(b)
        XCTAssertEqual(a.completions.first?.variant, .tiny)
        XCTAssertTrue(a.removedCompletions.isEmpty)
    }

    func testPromiseEditsLastWriteWins() throws {
        var (a, b, id) = try pair()
        try a.updatePromise(id, identity: "", full: "Read 12 pages", tiny: "Read one page", schedule: .daily, reminder: nil, on: day, at: t(50))
        try b.updatePromise(id, identity: "", full: "Read 15 pages", tiny: "Read one page", schedule: .daily, reminder: nil, on: day, at: t(60))
        a.merge(b)
        XCTAssertEqual(a.promise(id)?.full, "Read 15 pages")
        try a.setStatus(.archived, for: id, on: day.adding(days: 2), at: t(70))
        b.merge(a)
        XCTAssertEqual(b.promise(id)?.status, .archived)
    }

    func testMergeKeepsLocalSettings() throws {
        var (a, b, _) = try pair()
        a.settings.haptics = false
        b.settings.haptics = true
        b.settings.allowFiveActive = true
        a.merge(b)
        XCTAssertFalse(a.settings.haptics)
        XCTAssertFalse(a.settings.allowFiveActive)
    }

    func testCodecRoundTrip() throws {
        var (a, _, id) = try pair()
        let c = try a.record(id, variant: .full, on: day, at: t(10))
        try a.record(id, variant: .tiny, on: day.adding(days: 40), at: t(20))
        a.removeCompletion(c.id, at: t(30))
        a.refreshAwards()
        a.markAnnounced(a.awards.map(\.id))
        let blobs = SyncCodec.encode(a)
        XCTAssertTrue(blobs.keys.allSatisfy { $0.hasPrefix(SyncCodec.prefix) })
        XCTAssertEqual(blobs.keys.filter { $0.hasPrefix("op.c.") }.count, 2)
        var fresh = Ledger()
        fresh.merge(SyncCodec.decode(blobs))
        XCTAssertEqual(fresh.completions, a.completions)
        XCTAssertEqual(fresh.removedCompletions, a.removedCompletions)
        XCTAssertEqual(fresh.promises, a.promises)
        XCTAssertTrue(fresh.onboarded)
    }

    func testBackupRoundTrip() throws {
        var (a, _, id) = try pair()
        try a.record(id, variant: .full, on: day, at: t(10))
        let restored = try Backup.ledger(from: Backup.data(for: a))
        XCTAssertEqual(restored, a)
    }
}

final class SnapshotTests: XCTestCase {
    func testSnapshotCoversTodayAndAhead() throws {
        var ledger = Ledger()
        let today = DayKey(year: 2026, month: 6, day: 1) // Monday
        let read = try ledger.addPromise(identity: "Someone who makes time to read", full: "Read 10 pages", tiny: "Read one page", schedule: .daily, reminder: ReminderTime(hour: 21, minute: 0), on: today)
        try ledger.addPromise(identity: "", full: "Walk", tiny: "Step", schedule: Schedule(weekdays: [2]), reminder: nil, on: today)
        try ledger.record(read.id, variant: .tiny, on: today, at: Date())
        let snap = TodaySnapshot(ledger: ledger, today: today, now: Date())
        let d0 = snap.day(for: today)
        XCTAssertEqual(d0.scheduled, 2)
        XCTAssertEqual(d0.kept, 1)
        XCTAssertEqual(d0.items.first?.title, "Read one page")
        XCTAssertEqual(snap.day(for: today.adding(days: 1)).scheduled, 1)
        XCTAssertEqual(snap.day(for: today.adding(days: 1)).kept, 0)
        XCTAssertEqual(snap.day(for: today.adding(days: 30)).scheduled, 0)
        XCTAssertEqual(TodaySnapshot.inlineText(for: d0, hasPromises: true), "One Percent · 1 of 2")
        XCTAssertEqual(TodaySnapshot.inlineText(for: snap.day(for: today.adding(days: 30)), hasPromises: true), "Nothing scheduled.")
        let data = try JSONEncoder().encode(snap)
        XCTAssertEqual(try JSONDecoder().decode(TodaySnapshot.self, from: data), snap)
    }
}
