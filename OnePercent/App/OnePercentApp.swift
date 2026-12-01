import SwiftData
import SwiftUI

@main
struct OnePercentApp: App {
    @State private var clock = DayClock()

    init() {
        HapticsEngine.shared.prepare()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(clock)
                .preferredColorScheme(.dark)
                .tint(OnePercentTheme.pearl)
        }
        .modelContainer(for: [UserProfile.self, Goal.self, Habit.self, HabitLog.self])
    }
}
