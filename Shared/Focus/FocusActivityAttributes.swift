import ActivityKit
import Foundation

/// The Focus Timer Live Activity: Lock Screen banner and Dynamic Island.
struct FocusActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// When the session ends if it keeps running.
        var endDate: Date
        /// Seconds left, frozen while paused.
        var remaining: TimeInterval
        var isPaused: Bool
    }

    var habitTitle: String
    var anchorCue: String
    var totalSeconds: TimeInterval
    var isTwoMinute: Bool
}
