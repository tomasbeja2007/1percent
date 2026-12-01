import XCTest
@testable import OnePercentCore

final class DayKeyTests: XCTestCase {
    func testJulianRoundTripAndWeekday() {
        let d = DayKey(year: 2000, month: 1, day: 1)
        XCTAssertEqual(d.weekday, 7) // Saturday
        XCTAssertEqual(DayKey(julianDay: d.julianDay), d)
        XCTAssertEqual(DayKey(year: 2026, month: 12, day: 1).weekday, 3) // Tuesday
        XCTAssertEqual(DayKey(year: 2024, month: 2, day: 28).adding(days: 1), DayKey(year: 2024, month: 2, day: 29))
        XCTAssertEqual(DayKey(year: 2026, month: 12, day: 31).adding(days: 1), DayKey(year: 2027, month: 1, day: 1))
        XCTAssertEqual(DayKey(year: 2026, month: 1, day: 1).days(to: DayKey(year: 2027, month: 1, day: 1)), 365)
    }

    func testMonths() {
        XCTAssertEqual(DayKey(year: 2026, month: 2, day: 10).daysInMonth, 28)
        XCTAssertEqual(DayKey(year: 2028, month: 2, day: 10).daysInMonth, 29)
        XCTAssertEqual(DayKey(year: 2026, month: 1, day: 31).addingMonths(1), DayKey(year: 2026, month: 2, day: 28))
        XCTAssertEqual(DayKey(year: 2026, month: 1, day: 15).addingMonths(-1), DayKey(year: 2025, month: 12, day: 15))
    }

    func testMatchesFoundationAcrossDST() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        // 2026-03-08 is a spring-forward day in New York.
        let day = DayKey(year: 2026, month: 3, day: 8)
        XCTAssertEqual(DayKey(day.startDate(in: cal), calendar: cal), day)
        XCTAssertEqual(DayKey(day.noonDate(in: cal), calendar: cal), day)
        XCTAssertEqual(cal.component(.weekday, from: day.noonDate(in: cal)), day.weekday)
    }

    func testCodable() throws {
        let data = try JSONEncoder().encode([DayKey(year: 2026, month: 7, day: 4)])
        XCTAssertEqual(String(data: data, encoding: .utf8), "[\"2026-07-04\"]")
        XCTAssertEqual(try JSONDecoder().decode([DayKey].self, from: data), [DayKey(year: 2026, month: 7, day: 4)])
    }
}

final class LedgerTests: XCTestCase {
    let jan1 = DayKey(year: 2026, month: 1, day: 1) // Thursday
    let t0 = Date(timeIntervalSince1970: 1_767_225_600)

    func makeLedger() throws -> (Ledger, Promise) {
        var ledger = Ledger()
        let p = try ledger.addPromise(identity: "Someone who makes time to read", full: "Read 10 pages", tiny: "Read one page", schedule: .daily, reminder: nil, on: jan1)
        return (ledger, p)
    }

    func testRecordOncePerDay() throws {
        var (ledger, p) = try makeLedger()
        let c = try ledger.record(p.id, variant: .tiny, on: jan1, at: t0)
        XCTAssertEqual(c.actionText, "Read one page")
        XCTAssertThrowsError(try ledger.record(p.id, variant: .full, on: jan1, at: t0)) {
            XCTAssertEqual($0 as? LedgerError, .alreadyRecorded)
        }
        XCTAssertEqual(ledger.status(on: jan1), DayStatus(scheduled: 1, kept: 1, tinyKept: 1, totalCompletions: 1))
        XCTAssertNotNil(ledger.removeCompletion(c.id))
        XCTAssertEqual(ledger.status(on: jan1).kept, 0)
    }

    func testMaxThreeActive() throws {
        var (ledger, _) = try makeLedger()
        try ledger.addPromise(identity: "", full: "A", tiny: "a", schedule: .daily, reminder: nil, on: jan1)
        let third = try ledger.addPromise(identity: "", full: "B", tiny: "b", schedule: .daily, reminder: nil, on: jan1)
        XCTAssertThrowsError(try ledger.addPromise(identity: "", full: "C", tiny: "c", schedule: .daily, reminder: nil, on: jan1))
        try ledger.setStatus(.paused, for: third.id, on: jan1)
        try ledger.addPromise(identity: "", full: "C", tiny: "c", schedule: .daily, reminder: nil, on: jan1)
        XCTAssertThrowsError(try ledger.setStatus(.active, for: third.id, on: jan1))
    }

    func testHistoryKeepsTextAndScheduleThroughEdits() throws {
        var (ledger, p) = try makeLedger()
        let jan5 = jan1.adding(days: 4)
        try ledger.record(p.id, variant: .full, on: jan1, at: t0)
        // From Jan 5, weekdays only with new text.
        try ledger.updatePromise(p.id, identity: p.identity, full: "Read 20 pages", tiny: "Read two pages", schedule: .weekdaysOnly, reminder: nil, on: jan5)
        XCTAssertEqual(ledger.promise(p.id)!.term(on: jan1)!.full, "Read 10 pages")
        XCTAssertEqual(ledger.promise(p.id)!.term(on: jan5)!.full, "Read 20 pages")
        // Jan 3 2026 is a Saturday: still scheduled under the old daily term.
        XCTAssertTrue(ledger.promise(p.id)!.isScheduled(on: jan1.adding(days: 2)))
        // Jan 10 2026 is a Saturday under the new weekday term.
        XCTAssertFalse(ledger.promise(p.id)!.isScheduled(on: jan1.adding(days: 9)))
        // Archive from Jan 12; earlier history stays.
        try ledger.setStatus(.archived, for: p.id, on: jan1.adding(days: 11))
        XCTAssertTrue(ledger.promise(p.id)!.isScheduled(on: jan5))
        XCTAssertFalse(ledger.promise(p.id)!.isScheduled(on: jan1.adding(days: 12)))
        XCTAssertEqual(ledger.status(on: jan1).kept, 1)
        XCTAssertEqual(ledger.completions.first?.actionText, "Read 10 pages")
    }

    func testSameDayEditsCollapse() throws {
        var (ledger, p) = try makeLedger()
        try ledger.updatePromise(p.id, identity: p.identity, full: "Read 12 pages", tiny: p.tiny, schedule: .daily, reminder: nil, on: jan1)
        try ledger.updatePromise(p.id, identity: p.identity, full: "Read 10 pages", tiny: p.tiny, schedule: .daily, reminder: nil, on: jan1)
        XCTAssertEqual(ledger.promise(p.id)!.terms.count, 1)
        try ledger.setStatus(.paused, for: p.id, on: jan1.adding(days: 3))
        try ledger.setStatus(.active, for: p.id, on: jan1.adding(days: 3))
        XCTAssertEqual(ledger.promise(p.id)!.terms.count, 1)
    }

    func testCannotRecordUnscheduled() throws {
        var ledger = Ledger()
        let p = try ledger.addPromise(identity: "", full: "Walk", tiny: "Step", schedule: Schedule(weekdays: [2]), reminder: nil, on: jan1)
        XCTAssertThrowsError(try ledger.record(p.id, variant: .full, on: jan1, at: t0)) {
            XCTAssertEqual($0 as? LedgerError, .notScheduled)
        }
        XCTAssertThrowsError(try ledger.record(p.id, variant: .full, on: jan1.adding(days: -3), at: t0))
    }

    func testReorder() throws {
        var (ledger, a) = try makeLedger()
        let b = try ledger.addPromise(identity: "", full: "B", tiny: "b", schedule: .daily, reminder: nil, on: jan1)
        let c = try ledger.addPromise(identity: "", full: "C", tiny: "c", schedule: .daily, reminder: nil, on: jan1)
        ledger.moveListed(fromOffsets: IndexSet(integer: 2), toOffset: 0)
        XCTAssertEqual(ledger.listedPromises.map(\.id), [c.id, a.id, b.id])
        ledger.moveListed(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        XCTAssertEqual(ledger.listedPromises.map(\.id), [a.id, b.id, c.id])
    }

    func testRoundTripFile() throws {
        var (ledger, p) = try makeLedger()
        try ledger.record(p.id, variant: .full, on: jan1, at: t0)
        ledger.refreshAwards()
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString).appendingPathComponent("l.json")
        let file = LedgerFile(url: url)
        try file.save(ledger)
        XCTAssertEqual(try file.load(), ledger)
        try file.erase()
        XCTAssertNil(try file.load())
    }
}

final class AwardTests: XCTestCase {
    let start = DayKey(year: 2026, month: 3, day: 2)
    let pid = UUID()

    func completion(_ offset: Int, _ variant: Variant = .full, second: Double = 0) -> Completion {
        Completion(promiseID: pid, day: start.adding(days: offset), variant: variant, actionText: "x",
                   recordedAt: Date(timeIntervalSince1970: Double(offset) * 86_400 + second))
    }

    func testMilestones() {
        let log = (0..<40).map { completion($0 * 2) } // practice every other day
        let earned = AwardEngine.earned(from: log)
        XCTAssertEqual(earned[.firstLight], start)
        XCTAssertNil(earned[.smallSpark])
        XCTAssertEqual(earned[.threeRidges], start.adding(days: 4))
        XCTAssertEqual(earned[.sevenDays], start.adding(days: 12))
        XCTAssertEqual(earned[.longView], start.adding(days: 58))
        XCTAssertNil(earned[.returningLight])
        XCTAssertNil(earned[.hundredLights])
    }

    func testSeveralPromisesOnOneDayCountOnce() {
        let other = UUID()
        let log = [
            completion(0),
            Completion(promiseID: other, day: start, variant: .tiny, actionText: "y", recordedAt: Date(timeIntervalSince1970: 5)),
            completion(1),
        ]
        let earned = AwardEngine.earned(from: log)
        XCTAssertNil(earned[.threeRidges])
        XCTAssertEqual(earned[.smallSpark], start)
    }

    func testReturningLightNeedsSevenEmptyDates() {
        // Practice on day 0, then day 7: only six empty dates between.
        XCTAssertNil(AwardEngine.earned(from: [completion(0), completion(7)])[.returningLight])
        // Day 0 then day 8: seven complete empty dates.
        XCTAssertEqual(AwardEngine.earned(from: [completion(0), completion(8)])[.returningLight], start.adding(days: 8))
    }

    func testHundredLights() {
        var log: [Completion] = []
        for day in 0..<34 {
            for k in 0..<3 {
                log.append(Completion(promiseID: UUID(), day: start.adding(days: day), variant: .full, actionText: "x",
                                      recordedAt: Date(timeIntervalSince1970: Double(day * 100 + k))))
            }
        }
        // 100th completion is the first of day 33.
        XCTAssertEqual(AwardEngine.earned(from: log)[.hundredLights], start.adding(days: 33))
    }

    func testUndoRecomputesAndDoubleRecordNeverUnlocksEarly() throws {
        var ledger = Ledger()
        let day0 = start
        let p = try ledger.addPromise(identity: "", full: "Walk", tiny: "Step", schedule: .daily, reminder: nil, on: day0)
        try ledger.record(p.id, variant: .full, on: day0, at: Date())
        try ledger.record(p.id, variant: .full, on: day0.adding(days: 1), at: Date())
        XCTAssertThrowsError(try ledger.record(p.id, variant: .tiny, on: day0.adding(days: 1), at: Date()))
        XCTAssertEqual(ledger.refreshAwards().gained, [.firstLight])
        ledger.markAnnounced([.firstLight])

        let third = try ledger.record(p.id, variant: .tiny, on: day0.adding(days: 2), at: Date())
        let change = ledger.refreshAwards()
        XCTAssertEqual(change.gained, [.smallSpark, .threeRidges]) // two at once
        ledger.markAnnounced(change.gained)

        ledger.removeCompletion(third.id)
        let undone = ledger.refreshAwards()
        XCTAssertEqual(undone.lost, [.smallSpark, .threeRidges])
        XCTAssertEqual(undone.gained, [])
        XCTAssertNil(ledger.awardRecord(.threeRidges))
        XCTAssertEqual(ledger.awardRecord(.firstLight)?.earnedDay, day0)
    }

    func testFirstLightMovesToEarliestRemaining() throws {
        var ledger = Ledger()
        let p = try ledger.addPromise(identity: "", full: "Walk", tiny: "Step", schedule: .daily, reminder: nil, on: start)
        let first = try ledger.record(p.id, variant: .full, on: start, at: Date())
        try ledger.record(p.id, variant: .full, on: start.adding(days: 3), at: Date())
        ledger.refreshAwards()
        ledger.removeCompletion(first.id)
        ledger.refreshAwards()
        XCTAssertEqual(ledger.awardRecord(.firstLight)?.earnedDay, start.adding(days: 3))
    }

    func testSettleOnLoadPreventsRepeatAnnouncements() throws {
        var ledger = Ledger()
        let p = try ledger.addPromise(identity: "", full: "Walk", tiny: "Step", schedule: .daily, reminder: nil, on: start)
        try ledger.record(p.id, variant: .full, on: start, at: Date())
        ledger.settleAwardsOnLoad()
        XCTAssertEqual(ledger.refreshAwards().gained, [])
    }
}

final class CopyTests: XCTestCase {
    func testTodayHeadlines() {
        func s(_ scheduled: Int, _ kept: Int) -> DayStatus { DayStatus(scheduled: scheduled, kept: kept, tinyKept: 0, totalCompletions: kept) }
        XCTAssertEqual(Copy.today(status: s(1, 0), hasPromises: true, isReturning: false), .init(headline: "One promise for today.", count: "0 of 1 kept.", isFinal: false))
        XCTAssertEqual(Copy.today(status: s(2, 1), hasPromises: true, isReturning: false).headline, "One promise left today.")
        XCTAssertEqual(Copy.today(status: s(2, 2), hasPromises: true, isReturning: false), .init(headline: "You showed up today.", count: "2 of 2 kept.", isFinal: true))
        XCTAssertEqual(Copy.today(status: s(0, 0), hasPromises: true, isReturning: false).headline, "Nothing scheduled today.")
        XCTAssertEqual(Copy.today(status: s(3, 0), hasPromises: true, isReturning: true).headline, "Start with one small thing.")
        XCTAssertEqual(Copy.today(status: s(3, 0), hasPromises: true, isReturning: false).headline, "Three promises for today.")
    }

    func testReturning() {
        let today = DayKey(year: 2026, month: 6, day: 15)
        XCTAssertFalse(Copy.isReturning(today: today, lastPractice: nil, keptToday: 0))
        XCTAssertFalse(Copy.isReturning(today: today, lastPractice: today.adding(days: -1), keptToday: 0))
        XCTAssertTrue(Copy.isReturning(today: today, lastPractice: today.adding(days: -8), keptToday: 0))
        XCTAssertFalse(Copy.isReturning(today: today, lastPractice: today.adding(days: -8), keptToday: 1))
    }

    func testFirstPerson() {
        XCTAssertEqual(Copy.firstPerson("Someone who makes time to read"), "I make time to read")
        XCTAssertEqual(Copy.firstPerson("Someone who moves every day"), "I move every day")
        XCTAssertEqual(Copy.firstPerson("Someone who feels more present"), "I feel more present")
        XCTAssertEqual(Copy.firstPerson("Someone who is kind"), "I am kind")
        XCTAssertEqual(Copy.firstPerson("Someone who finishes things"), "I finish things")
        XCTAssertEqual(Copy.firstPerson("Someone who tidies up"), "I tidy up")
        XCTAssertEqual(Copy.firstPerson("A calmer parent"), "A calmer parent")
    }

    func testSmallLines() {
        XCTAssertEqual(Copy.completionAnnouncement(action: "Read one page", kept: 2, scheduled: 2), "Read one page. Two of two promises kept.")
        XCTAssertEqual(Copy.completionAnnouncement(action: "Walk", kept: 1, scheduled: 1), "Walk. One of one promise kept.")
        XCTAssertEqual(Copy.tinyLink("Read one page."), "Read one page instead.")
        XCTAssertEqual(Copy.reminderBody(full: "Read 10 pages", tiny: "Read one page"), "Read 10 pages. Or read one page.")
        XCTAssertEqual(Copy.awardAnnouncement([.firstLight]), "First Light earned")
        XCTAssertEqual(Copy.awardAnnouncement([.firstLight, .smallSpark]), "Two achievements earned")
        XCTAssertNotNil(Copy.seasonalWelcome(on: DayKey(year: 2027, month: 1, day: 1)))
        XCTAssertNil(Copy.seasonalWelcome(on: DayKey(year: 2026, month: 9, day: 8)))
    }

    func testObservation() throws {
        var ledger = Ledger()
        let start = DayKey(year: 2026, month: 5, day: 1)
        let p = try ledger.addPromise(identity: "", full: "Read 10 pages", tiny: "Read one page", schedule: .daily, reminder: nil, on: start)
        let today = start.adding(days: 12)
        for offset in [3, 4, 5, 7, 8, 9, 10, 11] {
            try ledger.record(p.id, variant: offset == 4 ? .tiny : .full, on: start.adding(days: offset), at: Date())
        }
        let obs = Insights.observation(in: ledger, today: today)
        // Today (open) is skipped: the last 10 scheduled days are offsets 2...11.
        XCTAssertEqual(obs?.text, "You kept “Read 10 pages” on 8 of the last 10 scheduled days.")
        XCTAssertEqual(obs?.detail, "One of those was the tiny version.")
        XCTAssertNil(Insights.observation(in: ledger, today: start.adding(days: 3)))
    }
}

final class SunMathTests: XCTestCase {
    func testStoryboardPoses() {
        for key in SunMath.riseKeys {
            XCTAssertEqual(SunMath.riseTravel(elapsed: key.t), key.v, accuracy: 1e-9)
        }
        XCTAssertEqual(SunMath.checkProgress(elapsed: 0.067), 0.5, accuracy: 1e-9)
        XCTAssertEqual(SunMath.checkProgress(elapsed: 0.2), 1)
    }

    func testRiseIsMonotoneAndSettlesWithoutOvershoot() {
        var previous = -1.0
        for ms in 0...520 {
            let v = SunMath.riseTravel(elapsed: Double(ms) / 1000)
            XCTAssertGreaterThanOrEqual(v, previous - 1e-12)
            XCTAssertLessThanOrEqual(v, 1 + 1e-12)
            previous = v
        }
        let late = SunMath.riseTravel(elapsed: 0.49) - SunMath.riseTravel(elapsed: 0.48)
        let mid = SunMath.riseTravel(elapsed: 0.23) - SunMath.riseTravel(elapsed: 0.22)
        XCTAssertLessThan(late, mid / 5) // decelerates into place
    }

    func testGeometry() {
        let r = 18.0
        let atZero = SunMath.centerOffset(fraction: 0, radius: r)
        XCTAssertGreaterThan(atZero, 0)
        XCTAssertLessThan(atZero, r * 0.5) // well over a third of the disk shows before anything is kept
        XCTAssertLessThan(SunMath.centerOffset(fraction: 0.5, radius: r), 0) // most of the disk
        XCTAssertLessThan(SunMath.centerOffset(fraction: 1, radius: r) + r, 0) // whole disk clear
        XCTAssertEqual(SunMath.bandOpacity(fraction: 1), 0.34, accuracy: 1e-9)
        XCTAssertEqual(SunMath.radius(forSceneHeight: 390), 39, accuracy: 1e-9)
        XCTAssertEqual(SunMath.radius(forSceneHeight: 600), 44, accuracy: 1e-9)
    }

    func testRetargetFromVisiblePose() {
        let t0 = Date(timeIntervalSince1970: 1000)
        var motion = SunMotion(settledAt: 0)
        motion.retarget(to: 1.0 / 3.0, at: t0)
        let mid = motion.value(at: t0.addingTimeInterval(0.15))
        motion.retarget(to: 2.0 / 3.0, at: t0.addingTimeInterval(0.15))
        XCTAssertEqual(motion.from, mid, accuracy: 1e-9)
        XCTAssertEqual(motion.value(at: t0.addingTimeInterval(0.15)), mid, accuracy: 1e-9)
        XCTAssertEqual(motion.value(at: t0.addingTimeInterval(1)), 2.0 / 3.0, accuracy: 1e-9)
        // Undo mid-rise eases back within 200 ms.
        motion.retarget(to: 1.0 / 3.0, at: t0.addingTimeInterval(0.55))
        XCTAssertEqual(motion.kind, .undo)
        XCTAssertGreaterThan(motion.value(at: t0.addingTimeInterval(0.65)), 1.0 / 3.0)
        XCTAssertEqual(motion.value(at: t0.addingTimeInterval(0.75)), 1.0 / 3.0, accuracy: 1e-9)
    }
}
