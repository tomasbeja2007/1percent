import SwiftData
import SwiftUI

@main
struct OnePercentApp: App {
    @State private var clock = DayClock()
    @State private var purchases = PurchaseManager()
    private let container: ModelContainer

    init() {
        HapticsEngine.shared.prepare()
        container = Self.makeContainer()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(clock)
                .environment(purchases)
                .preferredColorScheme(.dark)
                .tint(OnePercentTheme.pearl)
        }
        .modelContainer(container)
    }

    private static func makeContainer() -> ModelContainer {
        #if DEBUG
        if DebugLaunch.isDemo || DebugLaunch.onboardingStep != nil,
           let memory = DebugLaunch.inMemoryContainer() {
            if DebugLaunch.isDemo { DebugLaunch.seedDemo(in: ModelContext(memory)) }
            return memory
        }
        #endif
        do {
            return try ModelContainer(for: UserProfile.self, Goal.self, Habit.self, HabitLog.self)
        } catch {
            // A store that cannot open should not crash the app at launch.
            let memory = ModelConfiguration(isStoredInMemoryOnly: true)
            guard let fallback = try? ModelContainer(for: UserProfile.self, Goal.self, Habit.self, HabitLog.self,
                                                     configurations: memory) else {
                fatalError("1% could not create its data store: \(error)")
            }
            return fallback
        }
    }
}
