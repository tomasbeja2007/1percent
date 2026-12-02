import SwiftData
import SwiftUI

enum GoalEditorTarget: Identifiable {
    case new
    case edit(Goal)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let goal): goal.id.uuidString
        }
    }
}

/// Create or edit a goal and its daily 1% habit: identity, icon, optional
/// measurable target, daily step, 2-minute safety net, cue, time and focus timer.
struct GoalEditorView: View {
    let target: GoalEditorTarget
    /// Called instead of deleting in place, so a presenting detail screen can pop first.
    var onDelete: ((Goal) -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Goal.sortOrder) private var goals: [Goal]

    @State private var title = ""
    @State private var identity = ""
    @State private var icon = "figure.run"
    @State private var hasTarget = false
    @State private var targetValue = 10.0
    @State private var dailyStep = ""
    @State private var fallback = ""
    @State private var cue = AnchorCue.all[0].title
    @State private var time = TimeSlot.date(for: 7 * 60)
    @State private var hasTimer = false
    @State private var timerMinutes = 25
    @State private var healthLink = HealthLink.off
    @State private var isConfirmingDelete = false
    @State private var didLoad = false

    static let icons = [
        "figure.run", "book", "sparkles", "dollarsign", "dumbbell", "heart",
        "brain.head.profile", "leaf", "pencil", "music.note", "camera", "laptopcomputer",
        "figure.mind.and.body", "fork.knife", "bed.double", "globe"
    ]
    /// The shared anchor cues, plus the habit's own cue if it was written elsewhere.
    private var cues: [String] {
        let titles = AnchorCue.all.map(\.title)
        return titles.contains(cue) ? titles : titles + [cue]
    }

    private var editingGoal: Goal? {
        if case .edit(let goal) = target { return goal }
        return nil
    }

    private var canSave: Bool {
        !title.trimmed.isEmpty && !dailyStep.trimmed.isEmpty && !fallback.trimmed.isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Goal") {
                    TextField("Goal, e.g. Run a half marathon", text: $title)
                    TextField("Identity, e.g. Runner", text: $identity)
                    iconPicker
                }

                Section {
                    Toggle("Measurable target", isOn: $hasTarget.animation(OnePercentMotion.checkIn))
                    if hasTarget {
                        HStack {
                            Text("Target")
                            Spacer()
                            TextField("Target", value: $targetValue, format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .monospacedDigit()
                        }
                    }
                } footer: {
                    Text("For countable goals like books read or money saved. Without one, progress tracks the year’s votes.")
                }

                Section {
                    TextField("Daily 1% step, e.g. Run 10 minutes", text: $dailyStep)
                    TextField("2-minute version, e.g. Put on shoes", text: $fallback)
                } header: {
                    Text("Daily 1%")
                } footer: {
                    Text("The 2-minute version keeps the identity alive on low-energy days.")
                }

                Section("When") {
                    Picker("Habit cue", selection: $cue) {
                        ForEach(cues, id: \.self) { Text($0).tag($0) }
                    }
                    DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                }

                Section("Focus timer") {
                    Toggle("Use a focus timer", isOn: $hasTimer.animation(OnePercentMotion.checkIn))
                    if hasTimer {
                        Stepper(value: $timerMinutes, in: 1...120, step: timerMinutes < 10 ? 1 : 5) {
                            Text("\(timerMinutes) min").monospacedDigit()
                        }
                    }
                }

                if HealthSync.isAvailable {
                    Section {
                        Picker("Auto-check from", selection: $healthLink) {
                            ForEach(HealthLink.allCases) { link in
                                Text(link.title).tag(link)
                            }
                        }
                        .onChange(of: healthLink) { _, link in
                            guard link != .off else { return }
                            Task { _ = await HealthSync.requestAuthorization() }
                        }
                    } header: {
                        Text("Apple Health")
                    } footer: {
                        Text("When a matching workout or mindful session is logged in Health, this habit checks itself off.")
                    }
                }

                if editingGoal != nil {
                    Section {
                        Button("Delete goal", role: .destructive) { isConfirmingDelete = true }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(OnePercentTheme.obsidian.ignoresSafeArea())
            .tint(OnePercentTheme.silver)
            .navigationTitle(editingGoal == nil ? "New Goal" : "Edit Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .confirmationDialog("Delete this goal and its history?", isPresented: $isConfirmingDelete,
                                titleVisibility: .visible) {
                Button("Delete goal", role: .destructive, action: delete)
            }
            .onAppear(perform: load)
        }
        .presentationBackground(OnePercentTheme.obsidian)
        .preferredColorScheme(.dark)
    }

    private var iconPicker: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 10) {
            ForEach(Self.icons, id: \.self) { symbol in
                Button {
                    HapticsEngine.shared.selection()
                    withAnimation(OnePercentMotion.checkIn) { icon = symbol }
                } label: {
                    Image(systemName: symbol)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(icon == symbol ? OnePercentTheme.obsidian : OnePercentTheme.pearl)
                        .frame(width: 42, height: 42)
                        .background {
                            Circle()
                                .fill(icon == symbol ? AnyShapeStyle(OnePercentTheme.pearlFill)
                                                     : AnyShapeStyle(Color.white.opacity(0.06)))
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(symbol)
                .accessibilityAddTraits(icon == symbol ? .isSelected : [])
            }
        }
        .padding(.vertical, 6)
    }

    // MARK: Load & save

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        guard let goal = editingGoal else { return }
        title = goal.title
        identity = goal.identityLabel
        icon = goal.iconName
        hasTarget = goal.targetValue != nil
        targetValue = goal.targetValue ?? 10
        if let habit = goal.sortedHabits.first {
            dailyStep = habit.title
            fallback = habit.twoMinuteFallback
            cue = habit.anchorCue
            time = TimeSlot.date(for: habit.timeSlot)
            hasTimer = habit.timerSeconds != nil
            timerMinutes = max(1, (habit.timerSeconds ?? 25 * 60) / 60)
            healthLink = HealthLink(habit: habit)
        }
    }

    private func save() {
        let goal: Goal
        if let existing = editingGoal {
            goal = existing
        } else {
            goal = Goal(title: "", identityLabel: "", iconName: icon,
                        sortOrder: (goals.map(\.sortOrder).max() ?? -1) + 1)
            context.insert(goal)
        }
        goal.title = title.trimmed
        goal.identityLabel = identity.trimmed.isEmpty ? title.trimmed : identity.trimmed
        goal.iconName = icon
        goal.targetValue = hasTarget && targetValue > 0 ? targetValue : nil
        if let target = goal.targetValue { goal.currentValue = min(goal.currentValue, target) }

        let habit: Habit
        if let existing = goal.sortedHabits.first {
            habit = existing
        } else {
            habit = Habit(title: "", twoMinuteFallback: "", anchorCue: cue, timeSlot: 0)
            context.insert(habit)
            habit.goal = goal
        }
        habit.title = dailyStep.trimmed
        habit.twoMinuteFallback = fallback.trimmed
        habit.anchorCue = cue
        habit.timeSlot = TimeSlot.minutes(from: time)
        habit.timerSeconds = hasTimer ? timerMinutes * 60 : nil
        habit.healthKitWorkoutTypeRaw = healthLink == .off ? nil : healthLink.rawValue

        HabitActions.save(context)
        HapticsEngine.shared.checkIn()
        dismiss()
    }

    private func delete() {
        guard let goal = editingGoal else { return }
        dismiss()
        if let onDelete {
            onDelete(goal)
        } else {
            context.delete(goal)
            HabitActions.save(context)
        }
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
