import AppIntents
import Foundation
import SwiftData
import WidgetKit

/// Checks off (or undoes) today's 1% step for one habit, straight from the
/// medium Home Screen widget, without opening the app.
struct ToggleHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Check off a habit"
    static let description = IntentDescription("Marks today’s 1% step as done, or undoes it.")
    static let openAppWhenRun = false

    @Parameter(title: "Habit ID")
    var habitID: String

    init() {}

    init(habitID: UUID) {
        self.habitID = habitID.uuidString
    }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: habitID) else { return .result() }
        let container = try SharedStore.makeContainer()
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<Habit>(predicate: #Predicate { $0.id == id })
        guard let habit = try context.fetch(descriptor).first else { return .result() }

        let key = DayKey.string(for: .now, calendar: .current)
        if habit.kind(on: key)?.isVote == true {
            HabitActions.clear(habit, on: key, in: context)
        } else {
            HabitActions.record(habit, kind: .full, on: key, in: context)
        }
        SharedStore.noteExternalChange()
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
