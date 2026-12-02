import Foundation
import SwiftData

/// One SwiftData store shared by the app, the widgets and the check-in
/// intent, through the App Group `group.com.onepercent.app`.
enum SharedStore {
    static let appGroup = "group.com.onepercent.app"
    static let schema = Schema([UserProfile.self, Goal.self, Habit.self, HabitLog.self])

    /// The App Group folder, or nil when this build has no App Group entitlement.
    static var groupURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    }

    /// Shared settings between the app and its widgets.
    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroup) ?? .standard
    }

    static func makeContainer() throws -> ModelContainer {
        guard let groupURL else {
            return try ModelContainer(for: schema)
        }
        let url = groupURL.appendingPathComponent("OnePercent.store")
        moveLegacyStoreIfNeeded(to: url)
        return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
    }

    /// Before the widgets existed the store lived in the app's own
    /// Application Support folder. Copy it into the App Group once.
    private static func moveLegacyStoreIfNeeded(to destination: URL) {
        let files = FileManager.default
        guard !files.fileExists(atPath: destination.path),
              let support = files.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        let legacy = support.appendingPathComponent("default.store")
        guard files.fileExists(atPath: legacy.path) else { return }
        for suffix in ["", "-shm", "-wal"] {
            let from = URL(fileURLWithPath: legacy.path + suffix)
            let to = URL(fileURLWithPath: destination.path + suffix)
            if files.fileExists(atPath: from.path) {
                try? files.copyItem(at: from, to: to)
            }
        }
    }

    // MARK: Changes made outside the app

    private static let externalChangeKey = "externalChangeAt"

    /// Called by the widget check-in, so the app reloads when it next opens.
    static func noteExternalChange() {
        defaults.set(Date().timeIntervalSince1970, forKey: externalChangeKey)
    }

    static var lastExternalChange: TimeInterval {
        defaults.double(forKey: externalChangeKey)
    }
}
