import Foundation

extension AppStore {
    /// The store the app launches with. In Debug builds, launch arguments can
    /// start from a known state in a separate file, leaving real data alone:
    ///
    ///     -OPSeed fresh|today|midday|returning|history
    ///     -OPDate 2027-01-01T23:48:00
    static func makeForLaunch() -> AppStore {
        let clock = AppClock.fromLaunchArguments()
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-OPSeed"), i + 1 < args.count {
            let name = args[i + 1]
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("OnePercent-debug-\(name).json")
            let seed = DebugSeeds.ledger(named: name, today: clock.today(), now: clock.now())
            return AppStore(file: LedgerFile(url: url), clock: clock, seed: seed)
        }
        #endif
        return AppStore(clock: clock)
    }
}

#if DEBUG
enum DebugSeeds {
    static func ledger(named name: String, today: DayKey, now: Date) -> Ledger {
        var ledger = Ledger()
        guard name != "fresh" else { return ledger }
        ledger.onboarded = true
        let start = name == "history" ? today.adding(days: -48) : (name == "returning" ? today.adding(days: -30) : today)
        let read = try? ledger.addPromise(identity: "Someone who makes time to read", full: "Read 10 pages", tiny: "Read one page",
                                          schedule: .daily, reminder: nil, on: start)
        guard let read else { return ledger }
        if name == "today" { return ledger }

        let walk = try? ledger.addPromise(identity: "Someone who moves every day", full: "Walk for 15 minutes", tiny: "Walk for one minute",
                                          schedule: .daily, reminder: ReminderTime(hour: 7, minute: 30), on: start)
        switch name {
        case "midday":
            _ = try? ledger.record(read.id, variant: .full, on: today, at: now)
        case "returning":
            // Practiced for a while, then a missed week and more.
            for offset in 0..<20 where offset % 3 != 2 {
                let day = start.adding(days: offset)
                _ = try? ledger.record(read.id, variant: offset % 4 == 0 ? .tiny : .full, on: day, at: day.noonDate())
            }
        case "history":
            let journal = try? ledger.addPromise(identity: "Someone who feels more present", full: "Journal for five minutes",
                                                 tiny: "Write one sentence", schedule: Schedule(weekdays: [2, 4, 6]),
                                                 reminder: nil, on: start.adding(days: 10))
            for offset in 0..<48 {
                let day = start.adding(days: offset)
                if offset % 9 == 4 || (offset > 20 && offset < 29) { continue } // misses, and a week away
                _ = try? ledger.record(read.id, variant: offset % 5 == 0 ? .tiny : .full, on: day, at: day.noonDate())
                if let walk, offset % 2 == 0 {
                    _ = try? ledger.record(walk.id, variant: offset % 6 == 0 ? .tiny : .full, on: day, at: day.noonDate().addingTimeInterval(60))
                }
                if let journal, journal.isScheduled(on: day), offset % 3 != 0 {
                    _ = try? ledger.record(journal.id, variant: .full, on: day, at: day.noonDate().addingTimeInterval(120))
                }
            }
        default:
            break
        }
        return ledger
    }
}
#endif
