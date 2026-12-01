import Foundation

/// The App Group shared by the app and its widget extension.
/// Entitlement: com.apple.security.application-groups = [group.com.onepercent.app]
enum SharedStore {
    static let appGroupID = "group.com.onepercent.app"
    static let todayURL = URL(string: "onepercent://today")!

    private static var snapshotURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appendingPathComponent("today-snapshot.json")
    }

    /// Written by the app only. Returns false if the App Group isn't available
    /// (for example, a build without the entitlement); the app keeps working.
    @discardableResult
    static func write(_ snapshot: TodaySnapshot) -> Bool {
        guard let url = snapshotURL, let data = try? JSONEncoder().encode(snapshot) else { return false }
        do {
            try data.write(to: url, options: [.atomic])
            return true
        } catch {
            return false
        }
    }

    /// Read by widgets. Missing or unreadable data reads as "no promises yet".
    static func read() -> TodaySnapshot {
        guard let url = snapshotURL,
              let data = try? Data(contentsOf: url),
              let snapshot = try? JSONDecoder().decode(TodaySnapshot.self, from: data)
        else { return .empty }
        return snapshot
    }
}
