import SwiftUI

@main
struct OnePercentApp: App {
    @State private var store = AppStore.makeForLaunch()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .preferredColorScheme(.dark)
                .tint(Theme.apricot)
        }
    }
}
