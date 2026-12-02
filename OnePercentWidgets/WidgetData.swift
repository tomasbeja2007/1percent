import Foundation
import SwiftData
import WidgetKit

/// One habit row in a widget.
struct WidgetHabit: Identifiable, Hashable {
    let id: UUID
    let title: String
    let symbol: String
    let time: String
    let isDone: Bool
}

/// One month bar in the Year widget.
struct WidgetMonth: Hashable {
    let letter: String
    let value: Double
    let isCurrent: Bool
}

/// Everything the widgets show, read from the shared store.
struct OnePercentEntry: TimelineEntry {
    let date: Date
    let hasData: Bool
    let dayNumber: Int
    let votes: Int
    let total: Int
    let streak: Int
    let daysWon: Int
    let neverMissedTwice: Int
    let habits: [WidgetHabit]
    let months: [WidgetMonth]

    var progress: Double { total == 0 ? 0 : Double(votes) / Double(total) }
    var percent: Int { Int((progress * 100).rounded()) }
    var nextHabits: [WidgetHabit] { habits.filter { !$0.isDone } + habits.filter(\.isDone) }

    static func empty(_ date: Date) -> OnePercentEntry {
        OnePercentEntry(date: date, hasData: false, dayNumber: 1, votes: 0, total: 0, streak: 0,
                        daysWon: 0, neverMissedTwice: 100, habits: [], months: [])
    }

    static let placeholder = OnePercentEntry(
        date: .now, hasData: true, dayNumber: 14, votes: 3, total: 4, streak: 12, daysWon: 12, neverMissedTwice: 100,
        habits: [
            WidgetHabit(id: UUID(), title: "Run 10 minutes", symbol: "figure.run", time: "6:30 AM", isDone: true),
            WidgetHabit(id: UUID(), title: "Read 10 pages", symbol: "book", time: "8:00 AM", isDone: true),
            WidgetHabit(id: UUID(), title: "Ship one feature", symbol: "sparkles", time: "10:00 AM", isDone: true),
            WidgetHabit(id: UUID(), title: "Log daily spending", symbol: "dollarsign", time: "9:30 PM", isDone: false)
        ],
        months: (0..<12).map { WidgetMonth(letter: ["D", "J", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N"][$0],
                                           value: $0 == 0 ? 0.45 : 0, isCurrent: $0 == 0) }
    )
}

enum WidgetData {
    static func entry(at date: Date = .now) -> OnePercentEntry {
        guard let container = try? SharedStore.makeContainer() else { return .empty(date) }
        let context = ModelContext(container)
        guard let profile = (try? context.fetch(FetchDescriptor<UserProfile>()))?.first else { return .empty(date) }
        let habits = (try? context.fetch(FetchDescriptor<Habit>())) ?? []
        let engine = MomentumEngine(habits: habits.map(\.record), startDate: profile.startDate, now: date)
        let key = engine.todayKey

        let rows = habits
            .sorted { ($0.timeSlot, $0.title) < ($1.timeSlot, $1.title) }
            .map { habit in
                WidgetHabit(
                    id: habit.id,
                    title: habit.title,
                    symbol: habit.goal?.iconName ?? "circle",
                    time: TimeSlot.label(habit.timeSlot),
                    isDone: habit.kind(on: key)?.isVote == true
                )
            }

        let months = engine.monthlyOrbStats().map { stat in
            WidgetMonth(
                letter: stat.monthStart.formatted(.dateTime.month(.narrow)),
                value: stat.state == .current
                    ? Double(stat.daysWon) / Double(max(1, stat.daysInMonth))
                    : (stat.state == .past ? stat.winRate : 0),
                isCurrent: stat.state == .current
            )
        }

        return OnePercentEntry(
            date: date,
            hasData: true,
            dayNumber: engine.dayNumber,
            votes: engine.votesToday,
            total: engine.habits.count,
            streak: engine.currentStreak,
            daysWon: engine.daysWon,
            neverMissedTwice: Int((engine.neverMissedTwiceRate * 100).rounded()),
            habits: rows,
            months: months
        )
    }
}

/// Refreshes now and again just after midnight; the app and the check-in
/// intent also reload the widgets on every change.
struct OnePercentProvider: TimelineProvider {
    func placeholder(in context: Context) -> OnePercentEntry { .placeholder }

    func getSnapshot(in context: Context, completion: @escaping (OnePercentEntry) -> Void) {
        completion(context.isPreview ? .placeholder : WidgetData.entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<OnePercentEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let midnight = calendar.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0, second: 30),
                                         matchingPolicy: .nextTime) ?? now.addingTimeInterval(3600)
        let entries = [WidgetData.entry(at: now), WidgetData.entry(at: midnight)]
        completion(Timeline(entries: entries, policy: .after(midnight.addingTimeInterval(60))))
    }
}
