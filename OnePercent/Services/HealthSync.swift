import Foundation
import HealthKit
import SwiftData

/// What a habit can be linked to in Apple Health. Stored on the habit as its
/// raw value (`Habit.healthKitWorkoutTypeRaw`).
enum HealthLink: Int, CaseIterable, Identifiable {
    case off = 0
    case running, walking, cycling, swimming, strength, yoga, mindful

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .off: "Off"
        case .running: "Running"
        case .walking: "Walking"
        case .cycling: "Cycling"
        case .swimming: "Swimming"
        case .strength: "Strength training"
        case .yoga: "Yoga"
        case .mindful: "Mindful minutes"
        }
    }

    var workoutTypes: [HKWorkoutActivityType] {
        switch self {
        case .off, .mindful: []
        case .running: [.running]
        case .walking: [.walking, .hiking]
        case .cycling: [.cycling]
        case .swimming: [.swimming]
        case .strength: [.traditionalStrengthTraining, .functionalStrengthTraining]
        case .yoga: [.yoga, .mindAndBody]
        }
    }

    init(habit: Habit) {
        self = HealthLink(rawValue: habit.healthKitWorkoutTypeRaw ?? 0) ?? .off
    }
}

/// Apple Health auto-check: reads today's workouts and mindful sessions
/// (read-only) and checks off linked habits that haven't been done yet.
enum HealthSync {
    private static let store = HKHealthStore()

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Asks once, only when a habit is first linked to Apple Health.
    static func requestAuthorization() async -> Bool {
        guard isAvailable else { return false }
        var types: Set<HKObjectType> = [HKObjectType.workoutType()]
        if let mindful = HKObjectType.categoryType(forIdentifier: .mindfulSession) {
            types.insert(mindful)
        }
        do {
            try await store.requestAuthorization(toShare: [], read: types)
            return true
        } catch {
            return false
        }
    }

    /// Checks off today's linked habits that have a matching Health entry.
    @MainActor
    static func sync(habits: [Habit], in context: ModelContext, now: Date = .now, calendar: Calendar = .current) async {
        guard isAvailable else { return }
        let key = DayKey.string(for: now, calendar: calendar)
        let linked = habits.filter { HealthLink(habit: $0) != .off && $0.kind(on: key)?.isVote != true }
        guard !linked.isEmpty else { return }

        let start = calendar.startOfDay(for: now)
        let today = HKQuery.predicateForSamples(withStart: start, end: now, options: .strictStartDate)

        var workoutTypes: Set<HKWorkoutActivityType> = []
        if linked.contains(where: { !HealthLink(habit: $0).workoutTypes.isEmpty }) {
            let query = HKSampleQueryDescriptor(predicates: [.workout(today)], sortDescriptors: [])
            let workouts = (try? await query.result(for: store)) ?? []
            workoutTypes = Set(workouts.map(\.workoutActivityType))
        }

        var hadMindful = false
        if linked.contains(where: { HealthLink(habit: $0) == .mindful }),
           let mindful = HKObjectType.categoryType(forIdentifier: .mindfulSession) {
            let query = HKSampleQueryDescriptor(predicates: [.categorySample(type: mindful, predicate: today)],
                                                sortDescriptors: [])
            hadMindful = !((try? await query.result(for: store)) ?? []).isEmpty
        }

        for habit in linked {
            let link = HealthLink(habit: habit)
            let matched = link == .mindful ? hadMindful : !workoutTypes.isDisjoint(with: link.workoutTypes)
            if matched {
                HabitActions.record(habit, kind: .full, on: key, viaHealthKit: true, in: context)
            }
        }
    }
}
