import SwiftUI

@main
struct OnePercentApp: App {
    init() {
        HapticsEngine.shared.prepare()
    }

    var body: some Scene {
        WindowGroup {
            // Phase 1: the Motion Sandbox is the whole app until motion and
            // haptics are signed off on a real 120Hz iPhone.
            MotionSandboxView()
                .preferredColorScheme(.dark)
                .tint(OnePercentTheme.pearl)
        }
    }
}
