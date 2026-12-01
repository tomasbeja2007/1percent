import XCTest
@testable import OnePercentCore

final class MomentumEngineTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.firstWeekday = 1
        return calendar
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 9, _ min: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    private func key(_ y: Int, _ m: Int, _ d: Int) -> String {
        DayKey.string(for: date(y, m, d), calendar: calendar)
    }

    private func habit(_ title: String, slot: Int, _ entries: [String: CompletionKind] = [:]) -> HabitRecord {
        HabitRecord(id: UUID(), title: title, twoMinuteFallback: "\(title) for 2 min",
                    goalTitle: "Goal", timeSlot: slot, timerSeconds: nil, entries: entries)
    }

    private func engine(_ habits: [HabitRecord], start: Date, now: Date) -> MomentumEngine {
        MomentumEngine(habits: habits, startDate: start, now: now, calendar: calendar)
    }

    // MARK: Days

    func testDayKeyUsesLocalCalendarDayLateAtNight() {
        XCTAssertEqual(DayKey.string(for: date(2026, 3, 9, 23, 45), calendar: calendar), "2026-03-09")
        XCTAssertEqual(DayKey.date(from: "2026-03-09", calendar: calendar), calendar.startOfDay(for: date(2026, 3, 9)))
        XCTAssertNil(DayKey.date(from: "garbage", calendar: calendar))
    }

    func testDayNumberStartsAtOneAndSurvivesDaylightSaving() {
        XCTAssertEqual(engine([], start: date(2026, 3, 7), now: date(2026, 3, 7, 23)).dayNumber, 1)
        // US clocks spring forward on 8 March 2026.
        XCTAssertEqual(engine([], start: date(2026, 3, 7), now: date(2026, 3, 9, 0, 30)).dayNumber, 3)
        XCTAssertEqual(engine([], start: date(2026, 1, 1), now: date(2026, 12, 31)).dayNumber, 365)
    }

    func testClockBeforeStartClampsToDayOne() {
        let e = engine([], start: date(2026, 5, 10), now: date(2026, 5, 1))
        XCTAssertEqual(e.dayNumber, 1)
        XCTAssertTrue(e.completedDays.isEmpty)
    }

    // MARK: Today

    func testTodayProgressCountsFullAndTwoMinuteVotes() {
        let today = key(2026, 6, 3)
        let e = engine([
            habit("Run", slot: 360, [today: .full]),
            habit("Read", slot: 480, [today: .twoMinute]),
            habit("Ship", slot: 600, [today: .missed]),
            habit("Spend", slot: 1260)
        ], start: date(2026, 6, 1), now: date(2026, 6, 3))

        XCTAssertEqual(e.votesToday, 2)
        XCTAssertEqual(e.todayProgress, 0.5, accuracy: 0.0001)
        XCTAssertFalse(e.isTodayWon)
    }

    func testEmptyHabitsNeverWinOrDivideByZero() {
        let e = engine([], start: date(2026, 6, 1), now: date(2026, 6, 3))
        XCTAssertEqual(e.todayProgress, 0)
        XCTAssertFalse(e.isTodayWon)
        XCTAssertEqual(e.currentStreak, 0)
        XCTAssertNil(e.consistency)
        XCTAssertEqual(e.neverMissedTwiceRate, 1)
    }

    func testHabitsAreOrderedByTimeSlot() {
        let e = engine([habit("Night", slot: 1260), habit("Dawn", slot: 300)], start: date(2026, 6, 1), now: date(2026, 6, 1))
        XCTAssertEqual(e.habits.map(\.title), ["Dawn", "Night"])
    }

    // MARK: Streaks and totals

    func testStreakHoldsWhileTodayIsInProgressAndGrowsWhenWon() {
        let d1 = key(2026, 6, 1), d2 = key(2026, 6, 2), d3 = key(2026, 6, 3)
        var run = habit("Run", slot: 360, [d1: .full, d2: .full])
        let read = habit("Read", slot: 480, [d1: .full, d2: .twoMinute])

        var e = engine([run, read], start: date(2026, 6, 1), now: date(2026, 6, 3, 8))
        XCTAssertEqual(e.currentStreak, 2, "morning of day 3: yesterday's streak still stands")

        run.entries[d3] = .full
        var readDone = read
        readDone.entries[d3] = .full
        e = engine([run, readDone], start: date(2026, 6, 1), now: date(2026, 6, 3, 20))
        XCTAssertEqual(e.currentStreak, 3)
        XCTAssertEqual(e.daysWon, 3)
        XCTAssertEqual(e.votesCast, 6)
    }

    func testStreakBreaksAfterALostDay() {
        let e = engine([
            habit("Run", slot: 360, [key(2026, 6, 1): .full, key(2026, 6, 3): .full, key(2026, 6, 4): .full])
        ], start: date(2026, 6, 1), now: date(2026, 6, 4, 22))
        XCTAssertEqual(e.currentStreak, 2)
        XCTAssertEqual(e.daysWon, 3)
    }

    func testVotesBeforeStartOrInTheFutureAreIgnored() {
        let e = engine([
            habit("Run", slot: 360, [key(2026, 5, 31): .full, key(2026, 6, 1): .full, key(2026, 6, 9): .full])
        ], start: date(2026, 6, 1), now: date(2026, 6, 2))
        XCTAssertEqual(e.votesCast, 1)
    }

    // MARK: Never Miss Twice

    func testSingleMissesKeepNeverMissedTwiceAtHundredPercent() {
        let e = engine([
            habit("Run", slot: 360, [key(2026, 6, 1): .full, key(2026, 6, 3): .full, key(2026, 6, 5): .full])
        ], start: date(2026, 6, 1), now: date(2026, 6, 6))
        // Finished days 1...5; judged days 2...5; misses on 2 and 4 are never back to back.
        XCTAssertEqual(e.neverMissedTwiceRate, 1, accuracy: 0.0001)
    }

    func testBackToBackMissLowersTheRate() {
        let e = engine([
            habit("Run", slot: 360, [key(2026, 6, 1): .full, key(2026, 6, 4): .full, key(2026, 6, 5): .full])
        ], start: date(2026, 6, 1), now: date(2026, 6, 6))
        // Judged 2...5: day 3 follows a miss on day 2 → 3 of 4 clean.
        XCTAssertEqual(e.neverMissedTwiceRate, 0.75, accuracy: 0.0001)
    }

    func testGraceAndTwoMinuteProtect() {
        let e = engine([
            habit("Run", slot: 360, [key(2026, 6, 1): .full, key(2026, 6, 2): .grace, key(2026, 6, 4): .twoMinute])
        ], start: date(2026, 6, 1), now: date(2026, 6, 5))
        XCTAssertEqual(e.neverMissedTwiceRate, 1, accuracy: 0.0001)
    }

    func testRescueBannerTargetsFirstSlippedHabitUntilRescued() {
        let yesterday = key(2026, 6, 2), today = key(2026, 6, 3)
        let run = habit("Run", slot: 360, [yesterday: .full])
        var read = habit("Read", slot: 480)
        let ship = habit("Ship", slot: 600)

        var e = engine([ship, read, run], start: date(2026, 6, 1), now: date(2026, 6, 3))
        XCTAssertEqual(e.yesterdayMissedHabit?.title, "Read")

        read.entries[today] = .twoMinute
        e = engine([ship, read, run], start: date(2026, 6, 1), now: date(2026, 6, 3))
        XCTAssertEqual(e.yesterdayMissedHabit?.title, "Ship")
    }

    func testNoRescueBannerOnDayOne() {
        let e = engine([habit("Run", slot: 360)], start: date(2026, 6, 3), now: date(2026, 6, 3, 21))
        XCTAssertNil(e.yesterdayMissedHabit)
    }

    // MARK: Year

    func testTwelveMonthOrbsFromTheStartMonth() {
        let d = (1...14).map { key(2026, 11, $0) }
        let run = habit("Run", slot: 360, Dictionary(uniqueKeysWithValues: d.map { ($0, CompletionKind.full) }))
        let stats = engine([run], start: date(2026, 11, 1), now: date(2026, 11, 15)).monthlyOrbStats()

        XCTAssertEqual(stats.count, 12)
        XCTAssertEqual(stats[0].state, .current)
        XCTAssertEqual(stats[0].daysInMonth, 30)
        XCTAssertEqual(stats[0].trackedDays, 15)
        XCTAssertEqual(stats[0].daysWon, 14)
        XCTAssertEqual(stats[1].state, .upcoming)
        XCTAssertEqual(calendar.component(.month, from: stats[2].monthStart), 1, "journey wraps into the next year")
        XCTAssertEqual(stats[3].daysInMonth, 28, "February 2027")
    }

    func testPastMonthsKeepTheirWinRate() {
        let won = (1...15).map { key(2026, 4, $0) }
        let run = habit("Run", slot: 360, Dictionary(uniqueKeysWithValues: won.map { ($0, CompletionKind.full) }))
        let stats = engine([run], start: date(2026, 4, 1), now: date(2026, 5, 2)).monthlyOrbStats()
        XCTAssertEqual(stats[0].state, .past)
        XCTAssertEqual(stats[0].winRate, 0.5, accuracy: 0.0001)
        XCTAssertEqual(stats[1].state, .current)
    }

    func testJourneyDaysLeft() {
        let e = engine([], start: date(2026, 1, 1), now: date(2026, 1, 15))
        XCTAssertEqual(e.daysLeftInJourney, 351)
    }

    func testMilestones() {
        let won = (1...14).map { key(2026, 6, $0) }
        let run = habit("Run", slot: 360, Dictionary(uniqueKeysWithValues: won.map { ($0, CompletionKind.full) }))
        let milestones = engine([run], start: date(2026, 6, 1), now: date(2026, 6, 15)).milestones
        XCTAssertEqual(milestones.map(\.isUnlocked), [true, true, false, false])
        XCTAssertEqual(milestones[2].progress, 14.0 / 30.0, accuracy: 0.0001)
    }

    func testYearProgressForAGoal() {
        let run = habit("Run", slot: 360, [key(2026, 1, 1): .full, key(2026, 1, 2): .twoMinute, key(2026, 1, 3): .missed])
        let e = engine([run], start: date(2026, 1, 1), now: date(2026, 1, 3))
        XCTAssertEqual(e.yearProgress(for: [run.id]), 2.0 / 365.0, accuracy: 0.0001)
        XCTAssertEqual(e.yearProgress(for: []), 0)
    }

    // MARK: Forecast

    func testPaceForecast() {
        XCTAssertEqual(engine([habit("Run", slot: 1)], start: date(2026, 6, 1), now: date(2026, 6, 1)).projectedCompletionMonths, 12,
                       "no data yet: the plan")

        let perfect = (1...6).map { key(2026, 6, $0) }
        let all = habit("Run", slot: 1, Dictionary(uniqueKeysWithValues: perfect.map { ($0, CompletionKind.full) }))
        XCTAssertEqual(engine([all], start: date(2026, 6, 1), now: date(2026, 6, 7)).projectedCompletionMonths, 10)

        let half = [1, 3, 5].map { key(2026, 6, $0) }
        let some = habit("Run", slot: 1, Dictionary(uniqueKeysWithValues: half.map { ($0, CompletionKind.full) }))
        XCTAssertEqual(engine([some], start: date(2026, 6, 1), now: date(2026, 6, 7)).projectedCompletionMonths, 19)
    }

    // MARK: Weekly review

    func testWeeklyInsightFindsMostSkippedHabit() {
        let days = (1...7).map { key(2026, 6, $0) }
        let run = habit("Run", slot: 360, Dictionary(uniqueKeysWithValues: days.map { ($0, CompletionKind.full) }))
        var shipEntries = Dictionary(uniqueKeysWithValues: days.map { ($0, CompletionKind.full) })
        shipEntries[key(2026, 6, 2)] = nil
        shipEntries[key(2026, 6, 5)] = nil
        let ship = habit("Ship", slot: 1290, shipEntries)

        let insight = engine([run, ship], start: date(2026, 5, 1), now: date(2026, 6, 7, 19)).weeklyReviewInsight()
        XCTAssertEqual(insight.days, 7)
        XCTAssertEqual(insight.daysWon, 5)
        XCTAssertEqual(insight.votesCast, 12)
        XCTAssertEqual(insight.percent, 86)
        XCTAssertEqual(insight.mostSkipped?.habit.title, "Ship")
        XCTAssertEqual(insight.mostSkipped?.misses, 2)
        XCTAssertEqual(insight.headline, "86% week. One small tweak.")
    }

    func testWeeklyInsightOnAPerfectShortFirstWeek() {
        let days = (1...3).map { key(2026, 6, $0) }
        let run = habit("Run", slot: 360, Dictionary(uniqueKeysWithValues: days.map { ($0, CompletionKind.full) }))
        let insight = engine([run], start: date(2026, 6, 1), now: date(2026, 6, 3)).weeklyReviewInsight()
        XCTAssertEqual(insight.days, 3)
        XCTAssertNil(insight.mostSkipped)
        XCTAssertEqual(insight.headline, "100% week. Keep the system.")
    }

    func testTodayIsNeverCountedAsAMissInTheReview() {
        let run = habit("Run", slot: 360, [key(2026, 6, 1): .full])
        let insight = engine([run], start: date(2026, 6, 1), now: date(2026, 6, 2, 7)).weeklyReviewInsight()
        XCTAssertNil(insight.mostSkipped)
    }

    func testProgressOnADayAndTheCurrentWeek() {
        let e = engine([
            habit("Run", slot: 360, [key(2026, 6, 3): .full]),
            habit("Read", slot: 480, [key(2026, 6, 3): .grace])
        ], start: date(2026, 6, 1), now: date(2026, 6, 3))
        XCTAssertEqual(e.progress(on: date(2026, 6, 3)), 0.5, accuracy: 0.0001)
        XCTAssertEqual(e.progress(on: date(2026, 6, 2)), 0)

        let week = e.week(containing: date(2026, 6, 3))
        XCTAssertEqual(week.count, 7)
        XCTAssertEqual(calendar.component(.weekday, from: week[0]), calendar.firstWeekday)
        XCTAssertTrue(week.contains(calendar.startOfDay(for: date(2026, 6, 3))))
    }

    func testWeekKey() {
        XCTAssertEqual(DayKey.week(for: date(2026, 6, 7), calendar: calendar),
                       DayKey.week(for: date(2026, 6, 13), calendar: calendar))
        XCTAssertNotEqual(DayKey.week(for: date(2026, 6, 6), calendar: calendar),
                          DayKey.week(for: date(2026, 6, 7), calendar: calendar))
    }
}
