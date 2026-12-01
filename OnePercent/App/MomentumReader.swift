import SwiftData
import SwiftUI

/// Builds the current `MomentumEngine` from the store and hands it to its
/// content. Any view that shows momentum numbers wraps itself in this, so a
/// check-in anywhere refreshes every number everywhere on the next frame.
struct MomentumReader<Content: View>: View {
    @Query private var profiles: [UserProfile]
    @Query private var habits: [Habit]
    @Environment(DayClock.self) private var clock

    @ViewBuilder let content: (UserProfile, MomentumEngine) -> Content

    var body: some View {
        if let profile = profiles.first {
            content(profile, MomentumEngine(
                habits: habits.map(\.record),
                startDate: profile.startDate,
                now: clock.now
            ))
        }
    }
}
