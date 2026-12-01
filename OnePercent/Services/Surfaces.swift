import Foundation
import WidgetKit
import ActivityKit

// MARK: Widgets

/// Publishes the read-only snapshot widgets draw from, then asks WidgetKit
/// to refresh. Called after every saved change and on each new day.
@MainActor
enum WidgetBridge {
    private static var lastPublished: TodaySnapshot?

    static func publish(_ snapshot: TodaySnapshot) {
        guard snapshot != lastPublished else { return }
        lastPublished = snapshot
        SharedStore.write(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: Live Activity

/// Today's Live Activity: started when the app opens on a day with open
/// promises, updated on every change, ended when the day is resolved or the
/// date moves on. No timers, no alerts: updates are silent.
@MainActor
enum LiveActivityController {
    static func sync(day: TodaySnapshot.Day, enabled: Bool, allowStart: Bool, nextMidnight: Date) {
        let today = day.day.description
        let activities = Activity<TodayActivityAttributes>.activities

        // Anything from an earlier day, or everything if turned off, ends now.
        for activity in activities where !enabled || activity.attributes.day != today || day.scheduled == 0 {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        guard enabled, day.scheduled > 0 else { return }

        let state = TodayActivityAttributes.ContentState(day: day)
        let content = ActivityContent(state: state, staleDate: nextMidnight)
        let current = activities.first { $0.attributes.day == today && $0.activityState == .active }

        if let current {
            if day.isResolved {
                // Show the settled sunrise briefly, then let it go.
                Task { await current.end(content, dismissalPolicy: .after(min(nextMidnight, Date().addingTimeInterval(15 * 60)))) }
            } else {
                Task { await current.update(content) }
            }
        } else if allowStart, !day.isResolved, ActivityAuthorizationInfo().areActivitiesEnabled {
            _ = try? Activity.request(
                attributes: TodayActivityAttributes(day: today),
                content: content,
                pushType: nil
            )
        }
    }

    static func endAll() {
        for activity in Activity<TodayActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}

// MARK: iCloud

/// Optional sync through iCloud key-value storage, using the person's own
/// iCloud account. Off by default. The app never waits on it: local saves
/// come first, and remote changes are merged (last write wins per record)
/// whenever they arrive.
///
/// Entitlement: com.apple.developer.ubiquity-kvstore-identifier
@MainActor
final class CloudSync {
    private let store = NSUbiquitousKeyValueStore.default
    private var observer: NSObjectProtocol?
    var onRemoteChange: ((Ledger) -> Void)?

    /// False when the device isn't signed in to iCloud; sync then waits quietly.
    static var isAccountAvailable: Bool { FileManager.default.ubiquityIdentityToken != nil }

    var isRunning: Bool { observer != nil }

    func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: store,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.deliverRemote() }
        }
        store.synchronize()
        deliverRemote()
    }

    func stop() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
    }

    func push(_ ledger: Ledger) {
        guard isRunning else { return }
        for (key, value) in SyncCodec.encode(ledger) where store.data(forKey: key) != value {
            store.set(value, forKey: key)
        }
        store.synchronize()
    }

    private func deliverRemote() {
        let values = store.dictionaryRepresentation
            .filter { $0.key.hasPrefix(SyncCodec.prefix) }
            .compactMapValues { $0 as? Data }
        guard !values.isEmpty else { return }
        onRemoteChange?(SyncCodec.decode(values))
    }
}
