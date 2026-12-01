import Foundation
import Observation

/// The app's notion of "now" for day-level maths. It ticks over at local
/// midnight and whenever the app returns to the foreground, so Day N, the
/// rescue banner and 2m Mode roll over without a relaunch.
@MainActor
@Observable
final class DayClock {
    private(set) var now = Date()

    func refresh() {
        now = Date()
    }

    /// Sleeps until just after each local midnight, then refreshes. Runs for
    /// the lifetime of the calling task.
    func runMidnightTicks(calendar: Calendar = .current) async {
        while !Task.isCancelled {
            let next = calendar.nextDate(
                after: Date(),
                matching: DateComponents(hour: 0, minute: 0, second: 1),
                matchingPolicy: .nextTime
            ) ?? Date().addingTimeInterval(3600)
            let wait = max(1, next.timeIntervalSinceNow)
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            refresh()
        }
    }
}
