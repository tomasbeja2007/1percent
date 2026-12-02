import Foundation

/// A value snapshot of one habit and its history, so the engine never touches
/// SwiftData and can be unit-tested on its own.
struct HabitRecord: Equatable, Identifiable {
    var id: UUID
    var title: String
    var twoMinuteFallback: String
    var goalTitle: String
    /// Minutes after local midnight; also the habit's order on Today.
    var timeSlot: Int
    var timerSeconds: Int?
    /// Day key ("YYYY-MM-DD") → what happened that day.
    var entries: [String: CompletionKind]
}

/// Pure momentum maths for 1%: day counter, today's progress, streaks, days won,
/// votes cast, Never Miss Twice, the 12-month orb journey, the weekly review and
/// the pace forecast. Every date is read through the injected calendar, so the
/// numbers are evergreen and correct in any time zone.
struct MomentumEngine {
    let habits: [HabitRecord]
    let calendar: Calendar
    /// Local midnight of the user's first day.
    let startDay: Date
    /// Local midnight of the current day.
    let today: Date

    /// The plan behind the 12-month journey assumes this share of votes is cast.
    static let plannedConsistency = 0.8
    static let journeyMonths = 12

    init(habits: [HabitRecord], startDate: Date, now: Date, calendar: Calendar = .current) {
        self.habits = habits.sorted { ($0.timeSlot, $0.title) < ($1.timeSlot, $1.title) }
        self.calendar = calendar
        let start = calendar.startOfDay(for: startDate)
        let current = calendar.startOfDay(for: now)
        self.startDay = start
        self.today = max(current, start)
    }

    // MARK: Days

    func key(_ day: Date) -> String { DayKey.string(for: day, calendar: calendar) }

    var todayKey: String { key(today) }

    var yesterday: Date { day(offset: -1, from: today) }

    func day(offset: Int, from day: Date) -> Date {
        calendar.date(byAdding: .day, value: offset, to: day) ?? day
    }

    /// Whole calendar days from `a` to `b` (both local midnights).
    func dayDistance(from a: Date, to b: Date) -> Int {
        calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    /// Day 1 is the start day.
    var dayNumber: Int { dayDistance(from: startDay, to: today) + 1 }

    /// Every finished day of the journey: start ..< today.
    var completedDays: [Date] {
        (0..<max(0, dayNumber - 1)).map { day(offset: $0, from: startDay) }
    }

    /// Every day of the journey so far, including today.
    var elapsedDays: [Date] { completedDays + [today] }

    // MARK: Votes

    func kind(_ habit: HabitRecord, on day: Date) -> CompletionKind? {
        habit.entries[key(day)]
    }

    func isVote(_ habit: HabitRecord, on day: Date) -> Bool {
        kind(habit, on: day)?.isVote ?? false
    }

    func isProtected(_ habit: HabitRecord, on day: Date) -> Bool {
        kind(habit, on: day)?.protectsStreak ?? false
    }

    func votes(on day: Date) -> Int {
        habits.filter { isVote($0, on: day) }.count
    }

    /// A day is won when every habit got a vote (full or 2-minute).
    func isWon(_ day: Date) -> Bool {
        !habits.isEmpty && votes(on: day) == habits.count
    }

    /// Share of habits voted on a given day (0...1).
    func progress(on day: Date) -> Double {
        habits.isEmpty ? 0 : Double(votes(on: day)) / Double(habits.count)
    }

    /// The seven days of the calendar week containing `day`, in the user's
    /// own first-weekday order.
    func week(containing day: Date) -> [Date] {
        guard let start = calendar.dateInterval(of: .weekOfYear, for: day)?.start else { return [day] }
        return (0..<7).map { self.day(offset: $0, from: start) }
    }

    var votesToday: Int { votes(on: today) }

    var todayProgress: Double {
        habits.isEmpty ? 0 : Double(votesToday) / Double(habits.count)
    }

    var isTodayWon: Bool { isWon(today) }

    /// Consecutive won days ending today, or ending yesterday while today is
    /// still in progress, so the streak never drops just because it is morning.
    var currentStreak: Int {
        var cursor = isTodayWon ? today : yesterday
        var streak = 0
        while cursor >= startDay && isWon(cursor) {
            streak += 1
            cursor = day(offset: -1, from: cursor)
        }
        return streak
    }

    var daysWon: Int { elapsedDays.filter(isWon).count }

    var votesCast: Int {
        let range = Set(elapsedDays.map(key))
        return habits.reduce(0) { total, habit in
            total + habit.entries.filter { range.contains($0.key) && $0.value.isVote }.count
        }
    }

    // MARK: Never Miss Twice

    /// Share (0...1) of finished days on which no habit was missed two days in
    /// a row. Grace days and 2-minute votes both protect. Before there is a
    /// pair of finished days to judge, the rate is a clean 100%.
    var neverMissedTwiceRate: Double {
        neverMissedTwiceRate(over: completedDays)
    }

    func neverMissedTwiceRate(over days: [Date]) -> Double {
        let judged = days.filter { $0 > startDay }
        guard !judged.isEmpty, !habits.isEmpty else { return 1 }
        let clean = judged.filter { day in
            let previous = self.day(offset: -1, from: day)
            return !habits.contains { !isProtected($0, on: previous) && !isProtected($0, on: day) }
        }
        return Double(clean.count) / Double(judged.count)
    }

    /// First habit (in Today's order) that slipped yesterday and has not been
    /// rescued today. Drives the "Never Miss Twice: yesterday slipped" banner.
    var yesterdayMissedHabit: HabitRecord? {
        guard yesterday >= startDay else { return nil }
        return habits.first { !isProtected($0, on: yesterday) && !isVote($0, on: today) }
    }

    // MARK: Year journey

    enum MonthState: Equatable {
        case past, current, upcoming
    }

    struct MonthOrbStat: Equatable, Identifiable {
        let monthStart: Date
        let daysInMonth: Int
        /// Journey days in this month that have started (start ... today).
        let trackedDays: Int
        let daysWon: Int
        let state: MonthState

        var id: Date { monthStart }
        var winRate: Double { trackedDays == 0 ? 0 : Double(daysWon) / Double(trackedDays) }
    }

    /// The 12 monthly orbs of the journey, starting with the start month.
    func monthlyOrbStats() -> [MonthOrbStat] {
        guard let firstMonth = calendar.dateInterval(of: .month, for: startDay)?.start else { return [] }
        let currentMonth = calendar.dateInterval(of: .month, for: today)?.start ?? firstMonth

        return (0..<Self.journeyMonths).compactMap { index in
            guard let monthStart = calendar.date(byAdding: .month, value: index, to: firstMonth),
                  let interval = calendar.dateInterval(of: .month, for: monthStart) else { return nil }
            let length = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 30
            // Half-open: DateInterval.contains would also claim next month's 1st.
            let tracked = elapsedDays.filter { $0 >= interval.start && $0 < interval.end }
            let state: MonthState = monthStart < currentMonth ? .past : (monthStart == currentMonth ? .current : .upcoming)
            return MonthOrbStat(
                monthStart: monthStart,
                daysInMonth: length,
                trackedDays: tracked.count,
                daysWon: tracked.filter(isWon).count,
                state: state
            )
        }
    }

    /// The journey ends 12 months after the start day.
    var journeyEnd: Date {
        calendar.date(byAdding: .month, value: Self.journeyMonths, to: startDay) ?? startDay
    }

    var daysLeftInJourney: Int { max(0, dayDistance(from: today, to: journeyEnd)) }

    /// Share of a goal's planned year of votes already cast (0...1).
    func yearProgress(for habitIDs: Set<UUID>) -> Double {
        guard !habitIDs.isEmpty else { return 0 }
        let planned = Double(habitIDs.count * max(1, dayDistance(from: startDay, to: journeyEnd)))
        let cast = habits
            .filter { habitIDs.contains($0.id) }
            .reduce(0) { $0 + $1.entries.values.filter(\.isVote).count }
        return min(1, Double(cast) / planned)
    }

    // MARK: Pace forecast

    /// Share of possible votes cast over finished days. With no finished day yet,
    /// today's progress counts once something has been checked off.
    var consistency: Double? {
        guard !habits.isEmpty else { return nil }
        let days = completedDays
        if days.isEmpty {
            return votesToday > 0 ? todayProgress : nil
        }
        let possible = days.count * habits.count
        let cast = days.reduce(0) { $0 + votes(on: $1) }
        return Double(cast) / Double(possible)
    }

    /// Months to reach every goal at the current pace. The 12-month plan assumes
    /// 80% consistency, so a perfect pace finishes in 10 months and a slower one
    /// stretches out (bounded to 6...60).
    var projectedCompletionMonths: Int {
        let pace = max(consistency ?? Self.plannedConsistency, 0.05)
        let months = Double(Self.journeyMonths) * Self.plannedConsistency / pace
        return min(60, max(6, Int(months.rounded())))
    }

    // MARK: Milestones

    enum MilestoneKind: CaseIterable {
        case firstStep, fourteenDaySpark, thirtyDays, hundredDays

        var title: String {
            switch self {
            case .firstStep: "First Step"
            case .fourteenDaySpark: "14-Day Spark"
            case .thirtyDays: "30 Days"
            case .hundredDays: "100 Days"
            }
        }
    }

    struct Milestone: Equatable, Identifiable {
        let kind: MilestoneKind
        let current: Int
        let target: Int
        var id: String { kind.title }
        var isUnlocked: Bool { current >= target }
        var progress: Double { min(1, Double(current) / Double(target)) }
    }

    /// First Step: the first vote. The rest count days won.
    var milestones: [Milestone] {
        let won = daysWon
        return [
            Milestone(kind: .firstStep, current: min(votesCast, 1), target: 1),
            Milestone(kind: .fourteenDaySpark, current: won, target: 14),
            Milestone(kind: .thirtyDays, current: won, target: 30),
            Milestone(kind: .hundredDays, current: won, target: 100)
        ]
    }

    // MARK: Weekly review

    struct SkippedHabit: Equatable {
        let habit: HabitRecord
        let misses: Int
    }

    struct WeeklyInsight: Equatable {
        let days: Int
        let daysWon: Int
        let votesCast: Int
        let possibleVotes: Int
        let neverMissedTwiceRate: Double
        let mostSkipped: SkippedHabit?

        var winRate: Double { possibleVotes == 0 ? 0 : Double(votesCast) / Double(possibleVotes) }
        var percent: Int { Int((winRate * 100).rounded()) }

        var headline: String {
            if days == 0 || possibleVotes == 0 { return "A fresh week. Small steps." }
            if mostSkipped == nil { return "\(percent)% week. Keep the system." }
            if winRate < 0.5 { return "\(percent)% week. Make it smaller." }
            return "\(percent)% week. One small tweak."
        }
    }

    /// The last 7 days ending today (clipped to the start day). Today counts its
    /// votes but cannot be a miss yet.
    func weeklyReviewInsight() -> WeeklyInsight {
        let window = (0..<7).map { day(offset: -$0, from: today) }.filter { $0 >= startDay }.reversed()
        let days = Array(window)
        let finished = days.filter { $0 < today }

        let cast = days.reduce(0) { $0 + votes(on: $1) }
        let possible = days.count * habits.count

        // Most misses wins; on a tie, the habit earlier in the day.
        var skipped: SkippedHabit?
        for habit in habits {
            let misses = finished.filter { !isProtected(habit, on: $0) }.count
            if misses > 0 && misses > (skipped?.misses ?? 0) {
                skipped = SkippedHabit(habit: habit, misses: misses)
            }
        }

        return WeeklyInsight(
            days: days.count,
            daysWon: days.filter(isWon).count,
            votesCast: cast,
            possibleVotes: possible,
            neverMissedTwiceRate: neverMissedTwiceRate(over: finished),
            mostSkipped: skipped
        )
    }
}
