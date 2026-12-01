import Foundation
import Observation
import SwiftData

/// A preset goal on the Goal Picker (screen 08), with the daily-step and
/// 2-minute options offered on Tune Your Daily 1% (screen 10).
struct GoalPreset: Identifiable, Equatable {
    let id: String
    let title: String
    let icon: String
    let identity: String
    let habitOptions: [String]
    let fallbackOptions: [String]
    let anchor: String
    var target: Double? = nil
    var timerMinutes: Int? = nil

    static let all: [GoalPreset] = [
        GoalPreset(id: "marathon", title: "Run a Marathon", icon: "figure.run", identity: "Runner",
                   habitOptions: ["Run 5 minutes", "Run 10 minutes", "Run 20 minutes"],
                   fallbackOptions: ["Put on shoes + walk 2 min", "Stretch 2 min"],
                   anchor: "After waking up"),
        GoalPreset(id: "books", title: "Read 24 Books", icon: "book", identity: "Reader",
                   habitOptions: ["Read 5 pages", "Read 10 pages", "Read 20 pages"],
                   fallbackOptions: ["Read 1 page", "Open the book"],
                   anchor: "After morning coffee", target: 24),
        GoalPreset(id: "app", title: "Launch My App", icon: "sparkles", identity: "Builder",
                   habitOptions: ["Code for 15 min", "Ship one feature", "Code for 45 min"],
                   fallbackOptions: ["Write 1 line of code", "Open the project"],
                   anchor: "Deep work", timerMinutes: 25),
        GoalPreset(id: "savings", title: "Save $10k", icon: "dollarsign", identity: "Saver",
                   habitOptions: ["Log daily spending", "Move $10 to savings", "Review one expense"],
                   fallbackOptions: ["Open budget app", "Check your balance"],
                   anchor: "Before bed", target: 10_000),
        GoalPreset(id: "strength", title: "Build Strength", icon: "dumbbell", identity: "Lifter",
                   habitOptions: ["10 push-ups", "15-minute workout", "30-minute workout"],
                   fallbackOptions: ["5 push-ups", "Hold a 30s plank"],
                   anchor: "After work", timerMinutes: 15),
        GoalPreset(id: "calm", title: "Meditate Daily", icon: "figure.mind.and.body", identity: "Calm Mind",
                   habitOptions: ["Meditate 5 min", "Meditate 10 min", "Meditate 20 min"],
                   fallbackOptions: ["3 deep breaths", "Sit still for 1 min"],
                   anchor: "After waking up", timerMinutes: 10)
    ]
}

/// One goal being shaped during onboarding.
struct GoalDraft: Identifiable, Equatable {
    let id = UUID()
    var presetID: String?
    var title: String
    var icon: String
    var identity: String
    var habitTitle: String
    var fallback: String
    var anchor: String
    var timerMinutes: Int?
    var target: Double?
    /// Tapped on Who Are You Becoming? (screen 09).
    var identityClaimed = false

    var preset: GoalPreset? { GoalPreset.all.first { $0.id == presetID } }
    var habitOptions: [String] { preset?.habitOptions ?? [] }
    var fallbackOptions: [String] { preset?.fallbackOptions ?? [] }
}

/// The draft built across screens 02–16. Nothing touches SwiftData until
/// `commit(into:)` writes the whole system in one save at the paywall.
@Observable
final class OnboardingState {
    static let maxGoals = 4

    var name = ""
    var ageRange: String?
    var historyChoice: String?
    var blockers: Set<String> = []
    var drafts: [GoalDraft] = []
    var morningMinutes = 8 * 60
    var eveningMinutes = 21 * 60 + 30
    var remindersEnabled = false
    var strokes: [[CGPoint]] = []

    var firstName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// "Goals feel too overwhelming" starts everyone on the smallest daily step.
    private var startsSmall: Bool { blockers.contains(Blocker.tooBig.rawValue) }

    func isSelected(_ preset: GoalPreset) -> Bool {
        drafts.contains { $0.presetID == preset.id }
    }

    func toggle(_ preset: GoalPreset) {
        if let index = drafts.firstIndex(where: { $0.presetID == preset.id }) {
            drafts.remove(at: index)
        } else if drafts.count < Self.maxGoals {
            let habit = startsSmall ? preset.habitOptions.first : preset.habitOptions.dropFirst().first
            drafts.append(GoalDraft(
                presetID: preset.id,
                title: preset.title,
                icon: preset.icon,
                identity: preset.identity,
                habitTitle: habit ?? preset.habitOptions.first ?? "",
                fallback: preset.fallbackOptions.first ?? "",
                anchor: preset.anchor,
                timerMinutes: preset.timerMinutes,
                target: preset.target
            ))
        }
    }

    func addCustomGoal(_ title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, drafts.count < Self.maxGoals else { return }
        drafts.append(GoalDraft(
            presetID: nil,
            title: trimmed,
            icon: "star",
            identity: "Finisher",
            habitTitle: "",
            fallback: "Do it for 2 minutes",
            anchor: AnchorCue.all[0].title
        ))
    }

    /// Every draft has a daily step and a 2-minute version.
    var isTuned: Bool {
        !drafts.isEmpty && drafts.allSatisfy {
            !$0.habitTitle.trimmingCharacters(in: .whitespaces).isEmpty
                && !$0.fallback.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }

    var signatureLength: CGFloat { SignatureCanvas.length(of: strokes) }

    /// Writes the profile, goals and habits in one save. Day 1 is today.
    func commit(into context: ModelContext, now: Date = .now) {
        let profile = UserProfile(
            name: firstName,
            ageRange: ageRange ?? "",
            startDate: now,
            morningReminderMinutes: morningMinutes,
            eveningReminderMinutes: eveningMinutes
        )
        profile.historyChoice = historyChoice ?? ""
        profile.blockers = blockers.sorted()
        profile.remindersEnabled = remindersEnabled
        profile.signatureData = try? JSONEncoder().encode(strokes)
        context.insert(profile)

        for (index, draft) in drafts.enumerated() {
            let goal = Goal(title: draft.title, identityLabel: draft.identity, iconName: draft.icon,
                            targetValue: draft.target, sortOrder: index)
            let cue = AnchorCue.named(draft.anchor)
            let habit = Habit(
                title: draft.habitTitle.trimmingCharacters(in: .whitespacesAndNewlines),
                twoMinuteFallback: draft.fallback.trimmingCharacters(in: .whitespacesAndNewlines),
                anchorCue: draft.anchor,
                timeSlot: (cue?.defaultMinutes ?? 9 * 60) + index,
                timerSeconds: draft.timerMinutes.map { $0 * 60 }
            )
            context.insert(goal)
            context.insert(habit)
            habit.goal = goal
        }
        HabitActions.save(context)
    }
}

/// Momentum blockers on screen 05.
enum Blocker: String, CaseIterable, Identifiable {
    case tooBig, allOrNothing, forgetting, lowEnergy, slowResults

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tooBig: "Goals feel too overwhelming"
        case .allOrNothing: "I miss one day and give up"
        case .forgetting: "I forget until it’s too late"
        case .lowEnergy: "Low energy on hard days"
        case .slowResults: "I don’t see results fast enough"
        }
    }

    var symbol: String {
        switch self {
        case .tooBig: "scope"
        case .allOrNothing: "link"
        case .forgetting: "calendar"
        case .lowEnergy: "battery.25"
        case .slowResults: "timer"
        }
    }
}
