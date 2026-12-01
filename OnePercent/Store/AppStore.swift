import SwiftUI
import Observation

/// The single source of truth for the UI. Every change is applied to a copy of
/// the ledger, written to disk, and only then shown. If the write fails the UI
/// keeps the previous state and offers a retry.
@Observable
@MainActor
final class AppStore {
    struct SaveFailure: Identifiable {
        let id = UUID()
        let retry: () -> Void
    }

    private(set) var ledger: Ledger
    private(set) var today: DayKey
    var saveFailure: SaveFailure?
    /// Awards earned by the latest completion, announced once the sunrise settles.
    private(set) var pendingAwards: [AwardID] = []
    private(set) var pendingAwardsSource: UUID?
    /// Set when a stored file could not be read and was moved aside.
    var recoveredFromCorruptFile = false

    private let file: LedgerFile
    let clock: AppClock
    private let reminders = ReminderScheduler.shared

    init(file: LedgerFile = LedgerFile(url: LedgerFile.defaultURL()), clock: AppClock = .live, seed: Ledger? = nil) {
        self.file = file
        self.clock = clock
        self.today = clock.today()
        if let seed {
            var seeded = seed
            seeded.settleAwardsOnLoad()
            ledger = seeded
            try? file.save(seeded)
            return
        }
        do {
            var loaded = try file.load() ?? Ledger()
            loaded.settleAwardsOnLoad()
            ledger = loaded
        } catch {
            // Never overwrite a file we couldn't read: keep it beside the new one.
            let aside = file.url.deletingPathExtension().appendingPathExtension("unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: file.url, to: aside)
            ledger = Ledger()
            recoveredFromCorruptFile = true
        }
    }

    // MARK: Day

    /// Called on launch, on foreground, at midnight and on time-zone changes.
    func refreshDay() {
        let now = clock.today()
        if now != today {
            today = now
            pendingAwards = []
            pendingAwardsSource = nil
        }
        reminders.reschedule(ledger, today: today, now: clock.now())
    }

    // MARK: Derived state for Today

    var scheduledToday: [Promise] { ledger.scheduledPromises(on: today) }
    var todayStatus: DayStatus { ledger.status(on: today) }

    var isReturning: Bool {
        Copy.isReturning(today: today, lastPractice: ledger.lastPracticeDay(before: today), keptToday: todayStatus.kept)
    }

    var todayCopy: Copy.TodayCopy {
        Copy.today(status: todayStatus, hasPromises: !ledger.listedPromises.isEmpty, isReturning: isReturning)
    }

    var horizonPose: HorizonPose {
        let status = todayStatus
        return status.scheduled == 0 ? .neutralDay : HorizonPose(fraction: status.fraction)
    }

    func completion(for promise: Promise) -> Completion? {
        ledger.completion(for: promise.id, on: today)
    }

    // MARK: Writing

    @discardableResult
    private func commit(_ change: (inout Ledger) throws -> Void) -> Bool {
        var next = ledger
        do { try change(&next) } catch { return false }
        guard next != ledger else { return true }
        do {
            try file.save(next)
            ledger = next
            reminders.reschedule(next, today: today, now: clock.now())
            return true
        } catch {
            saveFailure = SaveFailure(retry: { [weak self] in self?.retrySave(next) })
            return false
        }
    }

    private func retrySave(_ next: Ledger) {
        do {
            try file.save(next)
            ledger = next
            reminders.reschedule(next, today: today, now: clock.now())
        } catch {
            saveFailure = SaveFailure(retry: { [weak self] in self?.retrySave(next) })
        }
    }

    // MARK: Completions

    /// Records a kept promise for today. Returns nil if nothing was recorded
    /// (already kept, the date rolled over under the UI, or the save failed).
    @discardableResult
    func complete(_ promiseID: UUID, variant: Variant) -> Completion? {
        let day = clock.today()
        guard day == today else {
            refreshDay()
            return nil
        }
        var recorded: Completion?
        var gained: [AwardID] = []
        let instant = clock.now()
        let saved = commit { ledger in
            recorded = try ledger.record(promiseID, variant: variant, on: day, at: instant)
            gained = ledger.refreshAwards().gained
            ledger.markAnnounced(gained)
        }
        guard saved, let completion = recorded else { return nil }
        if !gained.isEmpty {
            pendingAwards = gained
            pendingAwardsSource = completion.id
        }
        Haptics.completion(enabled: ledger.settings.haptics)
        let status = todayStatus
        Announcer.say(Copy.completionAnnouncement(action: completion.actionText, kept: status.kept, scheduled: status.scheduled))
        return completion
    }

    /// Reverses a completion from Today or from a day's detail. Awards are
    /// recomputed from what remains; nothing celebrates.
    func undo(_ completionID: UUID) {
        let saved = commit { ledger in
            guard ledger.removeCompletion(completionID) != nil else { throw LedgerError.unknownPromise }
            ledger.refreshAwards()
        }
        guard saved else { return }
        if pendingAwardsSource == completionID {
            pendingAwards = []
            pendingAwardsSource = nil
        }
        pendingAwards.removeAll { ledger.awardRecord($0) == nil }
    }

    func clearAwardAnnouncement() {
        pendingAwards = []
        pendingAwardsSource = nil
    }

    func markRevealed(_ award: AwardID) {
        commit { $0.revealedAwards.insert(award) }
    }

    // MARK: Promises

    @discardableResult
    func addPromise(identity: String, full: String, tiny: String, schedule: Schedule, reminder: ReminderTime?) -> Bool {
        commit { ledger in
            try ledger.addPromise(identity: identity, full: full, tiny: tiny, schedule: schedule, reminder: reminder, on: today)
        }
    }

    @discardableResult
    func updatePromise(_ id: UUID, identity: String, full: String, tiny: String, schedule: Schedule, reminder: ReminderTime?) -> Bool {
        commit { ledger in
            try ledger.updatePromise(id, identity: identity, full: full, tiny: tiny, schedule: schedule, reminder: reminder, on: today)
        }
    }

    @discardableResult
    func setStatus(_ status: PromiseStatus, for id: UUID) -> Bool {
        commit { try $0.setStatus(status, for: id, on: today) }
    }

    func movePromises(fromOffsets source: IndexSet, toOffset destination: Int) {
        commit { $0.moveListed(fromOffsets: source, toOffset: destination) }
    }

    // MARK: Onboarding

    @discardableResult
    func finishOnboarding(identity: String, full: String, tiny: String, schedule: Schedule, reminder: ReminderTime?) -> Bool {
        commit { ledger in
            if ledger.listedPromises.isEmpty {
                try ledger.addPromise(identity: identity, full: full, tiny: tiny, schedule: schedule, reminder: reminder, on: today)
            }
            if reminder != nil { ledger.settings.remindersEnabled = true }
            ledger.onboarded = true
        }
    }

    // MARK: Settings

    func setHaptics(_ on: Bool) {
        commit { $0.settings.haptics = on }
    }

    func setRemindersEnabled(_ on: Bool) {
        commit { $0.settings.remindersEnabled = on }
    }

    func eraseEverything() {
        do {
            try file.erase()
            ledger = Ledger()
            pendingAwards = []
            pendingAwardsSource = nil
            reminders.clearAll()
        } catch {
            saveFailure = SaveFailure(retry: { [weak self] in self?.eraseEverything() })
        }
    }
}
