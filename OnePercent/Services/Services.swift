import SwiftUI
import UIKit
import UserNotifications

// MARK: Clock

/// The app's sense of "now". Live by default; in Debug builds a launch
/// argument can start it at a fixed instant (it then keeps ticking), which is
/// how the 11:48 p.m., January 1 and midyear checks are run in the simulator:
///
///     -OPDate 2027-01-01T23:48:00
struct AppClock {
    var now: () -> Date

    func today(calendar: Calendar = .current) -> DayKey { DayKey(now(), calendar: calendar) }

    static let live = AppClock(now: { Date() })

    static func starting(at start: Date) -> AppClock {
        let launch = Date()
        return AppClock(now: { start.addingTimeInterval(Date().timeIntervalSince(launch)) })
    }

    static func fromLaunchArguments() -> AppClock {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-OPDate"), i + 1 < args.count {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = .current
            formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
            if let start = formatter.date(from: args[i + 1]) { return .starting(at: start) }
        }
        #endif
        return .live
    }
}

// MARK: Haptics

@MainActor
enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)

    static func prepare() { light.prepare() }

    /// One light impact per kept promise, no sound. Never a second "success"
    /// haptic. UIKit already honours the system-wide haptics switch.
    static func completion(enabled: Bool) {
        guard enabled else { return }
        light.impactOccurred()
    }
}

// MARK: Reminders

/// Local reminders. Each active promise with a reminder time gets one-shot
/// notifications for its scheduled days over the next two weeks, skipping a
/// day once it has been kept. Rebuilt whenever state changes or the app opens.
@MainActor
final class ReminderScheduler {
    static let shared = ReminderScheduler()
    private let prefix = "onepercent.reminder."
    private let horizonDays = 14
    private var center: UNUserNotificationCenter { .current() }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    /// Asks only when the user turns a reminder on.
    func requestAuthorization() async -> Bool {
        let status = await authorizationStatus()
        switch status {
        case .authorized, .provisional, .ephemeral: return true
        case .denied: return false
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        @unknown default: return false
        }
    }

    func reschedule(_ ledger: Ledger, today: DayKey, now: Date) {
        Task { await rebuild(ledger, today: today, now: now) }
    }

    private func rebuild(_ ledger: Ledger, today: DayKey, now: Date) async {
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)

        guard ledger.settings.remindersEnabled else { return }
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }

        let calendar = Calendar.current
        for promise in ledger.activePromises {
            guard let reminder = promise.reminder else { continue }
            for offset in 0..<horizonDays {
                let day = today.adding(days: offset)
                guard promise.isScheduled(on: day), ledger.completion(for: promise.id, on: day) == nil else { continue }
                var parts = DateComponents(year: day.year, month: day.month, day: day.day, hour: reminder.hour, minute: reminder.minute)
                parts.calendar = calendar
                if let fire = calendar.date(from: parts), fire <= now { continue }

                let content = UNMutableNotificationContent()
                content.title = Copy.firstPerson(promise.identity).isEmpty ? "One Percent" : Copy.firstPerson(promise.identity)
                content.body = Copy.reminderBody(full: promise.full, tiny: promise.tiny)
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                let request = UNNotificationRequest(identifier: "\(prefix)\(promise.id.uuidString).\(day)", content: content, trigger: trigger)
                try? await center.add(request)
            }
        }
    }

    func clearAll() {
        center.removeAllPendingNotificationRequests()
    }
}

// MARK: Accessibility

@MainActor
enum Announcer {
    static func say(_ text: String) {
        AccessibilityNotification.Announcement(text).post()
    }
}
