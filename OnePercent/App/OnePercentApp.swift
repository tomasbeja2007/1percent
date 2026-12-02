import SwiftData
import SwiftUI

@main
struct OnePercentApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var clock = DayClock()
    @State private var purchases = PurchaseManager()
    @State private var container: ModelContainer
    /// Bumped when the store is reopened, so every screen rebuilds on fresh data.
    @State private var generation = 0
    @State private var seenExternalChange = SharedStore.lastExternalChange

    init() {
        HapticsEngine.shared.prepare()
        _container = State(initialValue: Self.makeContainer())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .id(generation)
                .environment(clock)
                .environment(purchases)
                .preferredColorScheme(.dark)
                .tint(OnePercentTheme.pearl)
        }
        .modelContainer(container)
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            reloadIfChangedElsewhere()
        }
    }

    /// A widget check-in writes to the shared store from another process.
    /// Reopen the store so Today shows it, unless a focus session is running.
    private func reloadIfChangedElsewhere() {
        let latest = SharedStore.lastExternalChange
        guard latest > seenExternalChange, !FocusActivityController.isSessionActive else { return }
        seenExternalChange = latest
        guard let fresh = try? SharedStore.makeContainer() else { return }
        container = fresh
        generation += 1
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
            return try SharedStore.makeContainer()
        } catch {
            // A store that cannot open should not crash the app at launch.
            let memory = ModelConfiguration(isStoredInMemoryOnly: true)
            guard let fallback = try? ModelContainer(for: SharedStore.schema, configurations: memory) else {
                fatalError("1% could not create its data store: \(error)")
            }
            return fallback
        }
    }
}
