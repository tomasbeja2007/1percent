import ActivityKit
import Foundation

/// Starts, updates and ends the Focus Timer Live Activity (Lock Screen and
/// Dynamic Island). Does nothing when Live Activities are turned off.
@MainActor
enum FocusActivityController {
    private static var current: Activity<FocusActivityAttributes>?

    /// True while a Focus session is on screen, whether or not Live Activities are allowed.
    static var isSessionActive = false

    /// Starts the activity on the first call for a session, then keeps it in step.
    static func sync(habitTitle: String, anchorCue: String, clock: FocusClock, isTwoMinute: Bool) {
        isSessionActive = true
        let state = FocusActivityAttributes.ContentState(
            endDate: clock.projectedEnd(at: .now),
            remaining: clock.remaining(at: .now),
            isPaused: !clock.isRunning
        )
        let content = ActivityContent(state: state, staleDate: state.endDate.addingTimeInterval(60))

        if let current {
            Task { await current.update(content) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = FocusActivityAttributes(
            habitTitle: habitTitle,
            anchorCue: anchorCue,
            totalSeconds: clock.duration,
            isTwoMinute: isTwoMinute
        )
        current = try? Activity.request(attributes: attributes, content: content, pushType: nil)
    }

    static func end() {
        isSessionActive = false
        guard let activity = current else { return }
        current = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }
}
