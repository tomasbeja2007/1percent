import XCTest
@testable import OnePercentCore

final class MomentsTests: XCTestCase {
    let start = DayKey(year: 2026, month: 1, day: 1)

    func ledger(practicedDays: Int) throws -> (Ledger, UUID) {
        var ledger = Ledger()
        let p = try ledger.addPromise(identity: "", full: "Read", tiny: "Page", schedule: .daily, reminder: nil, on: start)
        for i in 0..<practicedDays {
            try ledger.record(p.id, variant: .full, on: start.adding(days: i * 2), at: Date(timeIntervalSince1970: Double(i)))
        }
        return (ledger, p.id)
    }

    func testMilestones() throws {
        var (l, _) = try ledger(practicedDays: 29)
        XCTAssertNil(Moments.milestoneToShow(in: l))
        (l, _) = try ledger(practicedDays: 30)
        XCTAssertEqual(Moments.milestoneToShow(in: l), 30)
        Moments.markShown(30, in: &l)
        XCTAssertNil(Moments.milestoneToShow(in: l))
        // Jumping past two at once shows only the highest, once.
        var (big, _) = try ledger(practicedDays: 120)
        XCTAssertEqual(Moments.milestoneToShow(in: big), 100)
        Moments.markShown(100, in: &big)
        XCTAssertEqual(big.shownMilestones, [30, 100])
        XCTAssertEqual(Moments.practicedLine(27), "You've practiced on 27 days.")
    }

    func testQuietLine() throws {
        var (l, id) = try ledger(practicedDays: 0)
        let today = start.adding(days: 1)
        XCTAssertTrue(Moments.shouldShowQuietLine(in: l, today: today))
        l.quietLineDay = today
        XCTAssertFalse(Moments.shouldShowQuietLine(in: l, today: today), "once per day")
        l.quietLineDay = nil
        try l.record(id, variant: .tiny, on: today, at: Date())
        XCTAssertFalse(Moments.shouldShowQuietLine(in: l, today: today), "gone after keeping something")
        XCTAssertFalse(Moments.shouldShowQuietLine(in: l, today: start), "nothing scheduled the day before the promise existed")
    }

    func testEarlyLine() throws {
        var (l, _) = try ledger(practicedDays: 1)
        XCTAssertFalse(Moments.shouldShowEarlyLine(in: l, today: start.adding(days: 6)))
        XCTAssertTrue(Moments.shouldShowEarlyLine(in: l, today: start.adding(days: 7)))
        l.earlyLineShown = true
        XCTAssertFalse(Moments.shouldShowEarlyLine(in: l, today: start.adding(days: 30)))
    }

    func testNoteSurvivesSaveAndSyncTextOnly() throws {
        var (a, _) = try ledger(practicedDays: 1)
        a.note = LaterNote(text: "Read before the phone.", photoFileName: "note-photo.jpg", createdDay: start)
        let restored = try Backup.ledger(from: Backup.data(for: a))
        XCTAssertEqual(restored.note, a.note)
        var b = Ledger()
        b.merge(SyncCodec.decode(SyncCodec.encode(a)))
        XCTAssertEqual(b.note?.text, "Read before the phone.")
        XCTAssertNil(b.note?.photoFileName)
    }
}
