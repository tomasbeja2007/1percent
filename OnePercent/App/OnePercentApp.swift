import SwiftUI

@main
struct OnePercentApp: App {
    @State private var store = AppStore.makeForLaunch()

    var body: some Scene {
        WindowGroup {
            GeometryReader { proxy in
                RootView()
                    // 20 pt margins on compact phones, 24 pt on larger ones.
                    .environment(\.sideMargin, proxy.size.width >= 400 ? 24 : Theme.sideMargin)
            }
            .environment(store)
            .preferredColorScheme(.dark)
            .tint(Theme.apricot)
        }
    }
}
