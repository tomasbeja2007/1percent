import Foundation
#if canImport(ActivityKit)
import ActivityKit

/// Live Activity for the current day. Compiled into both the app (which
/// starts, updates and ends it) and the widget extension (which draws it).
struct TodayActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        struct Row: Codable, Hashable, Identifiable {
            var id: UUID
            var title: String
            var kept: Bool
        }

        var rows: [Row]
        var kept: Int
        var scheduled: Int

        var remaining: Int { max(0, scheduled - kept) }
        var fraction: Double { scheduled == 0 ? 0 : Double(kept) / Double(scheduled) }

        init(day: TodaySnapshot.Day) {
            rows = day.items.map { Row(id: $0.id, title: $0.title, kept: $0.state.isKept) }
            kept = day.kept
            scheduled = day.scheduled
        }
    }

    /// The local date this activity belongs to, as yyyy-MM-dd.
    var day: String
}
#endif
