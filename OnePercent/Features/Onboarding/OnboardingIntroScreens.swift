import SwiftUI

// MARK: - 01 Welcome

/// Opal-style opening: one dark orb that gathers light with each tap, then
/// the promise and the compounding path from Day 1 to Day 365.
struct WelcomeScreen: View {
    let onContinue: () -> Void

    @State private var phase = 0

    private let lines = ["Small steps.", "Every day.", "Massive shift."]

    var body: some View {
        VStack(spacing: 0) {
            Text("1%")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(OnePercentTheme.pearl)
                .padding(.top, 14)

            Spacer(minLength: 12)

            ObsidianOrbView(.heroToday, progress: phase == 2 ? 1 : 0, light: [0.05, 0.45, 1][phase], interactive: false)
                .scaleEffect(phase == 2 ? 0.82 : 0.95)
                .animation(OnePercentMotion.navigation, value: phase)

            VStack(spacing: 10) {
                Text(lines[phase])
                    .font(.system(size: 34, weight: .regular, design: .serif))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .id(phase)
                    .transition(.morph)

                if phase == 2 {
                    Text("Turn big goals into 1% daily habits that compound.")
                        .font(.system(size: 15))
                        .foregroundStyle(OnePercentTheme.silver)
                        .multilineTextAlignment(.center)
                        .transition(.morph)
                    compoundingPath
                        .padding(.top, 8)
                        .transition(.morph)
                }
            }
            .padding(.top, 10)
            .padding(.horizontal, OnePercentTheme.Spacing.screen)

            Spacer(minLength: 12)

            if phase < 2 {
                Text("Tap to continue")
                    .eyebrowStyle()
                    .padding(.bottom, 28)
                    .transition(.opacity)
            } else {
                Button("Start my 1%", action: onContinue)
                    .buttonStyle(.pearl)
                    .padding(.horizontal, OnePercentTheme.Spacing.screen)
                    .padding(.bottom, 8)
                    .transition(.opacity.combined(with: .offset(y: 8)))
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard phase < 2 else { return }
            HapticsEngine.shared.selection()
            withAnimation(OnePercentMotion.navigation) { phase += 1 }
        }
        .accessibilityAction(named: "Continue") {
            if phase < 2 { phase += 1 } else { onContinue() }
        }
    }

    private var compoundingPath: some View {
        HStack(spacing: 6) {
            step("Day 1", "Run 10 min", lit: true)
            Image(systemName: "arrow.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(OnePercentTheme.dim)
            step("Day 30", "First 5K", lit: true)
            Image(systemName: "arrow.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(OnePercentTheme.dim)
            step("1% × 365", "Marathon", lit: false)
        }
    }

    private func step(_ day: String, _ label: String, lit: Bool) -> some View {
        VStack(spacing: 2) {
            Text(day)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(lit ? OnePercentTheme.pearl : OnePercentTheme.silver)
            HStack(spacing: 3) {
                if lit { Image(systemName: "checkmark").font(.system(size: 8, weight: .bold)) }
                Text(label)
            }
            .font(.system(size: 11))
            .foregroundStyle(OnePercentTheme.silver)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .obsidianGlass(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

// MARK: - 02 Name

struct NameScreen: View {
    @Bindable var state: OnboardingState
    let onContinue: () -> Void

    @FocusState private var focused: Bool

    var body: some View {
        OnboardingScaffold {
            ConversationHeader(
                faded: ["I’ll help you get 1% better every day."],
                question: "First, what should I call you?",
                hint: "We’ll build your 1% system around you."
            )
            TextField("", text: $state.name, prompt: Text("Your first name").foregroundColor(OnePercentTheme.dim))
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(OnePercentTheme.pearl)
                .textContentType(.givenName)
                .autocorrectionDisabled()
                .submitLabel(.continue)
                .focused($focused)
                .padding(.horizontal, 14)
                .frame(height: 50)
                .obsidianGlass(RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous))
                .onSubmit { if !state.firstName.isEmpty { onContinue() } }
        } footer: {
            Button("Continue", action: onContinue)
                .buttonStyle(.pearl)
                .disabled(state.firstName.isEmpty)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { focused = true }
        }
    }
}

// MARK: - 03 Age range

struct AgeScreen: View {
    @Bindable var state: OnboardingState
    let onContinue: () -> Void

    static let ranges = ["Under 18", "18–24", "25–34", "35–44", "45+"]

    @State private var didPick = false

    var body: some View {
        OnboardingScaffold {
            ConversationHeader(
                faded: ["First, what should I call you?"],
                echo: "Hi, \(state.firstName).",
                question: "How old are you?",
                hint: "One tap. It helps us pace your plan."
            )
            VStack(spacing: 8) {
                ForEach(Self.ranges, id: \.self) { range in
                    ChoiceRow(title: range, isSelected: state.ageRange == range) {
                        select(range)
                    }
                }
            }
        } footer: {
            EmptyView()
        }
    }

    /// Auto-advances after a soft haptic.
    private func select(_ range: String) {
        guard !didPick else { return }
        didPick = true
        HapticsEngine.shared.selection()
        state.ageRange = range
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28, execute: onContinue)
    }
}

// MARK: - 04 History

struct HistoryScreen: View {
    @Bindable var state: OnboardingState
    let onContinue: () -> Void

    static let choices = ["This is my first year", "2–3 years", "4–5 years", "Too many to count"]

    @State private var didPick = false

    private var echo: String {
        switch state.ageRange {
        case "Under 18": "Starting early is a superpower."
        case "18–24": "A great time to build the base."
        case "45+": "Every year counts more now."
        default: "Old enough to know what matters."
        }
    }

    var body: some View {
        OnboardingScaffold {
            ConversationHeader(
                faded: ["How old are you?"],
                echo: echo,
                question: "How many years have you set the same goals?",
                hint: "Be honest. This shapes how 1% paces your plan."
            )
            VStack(spacing: 8) {
                ForEach(Self.choices, id: \.self) { choice in
                    ChoiceRow(title: choice, isSelected: state.historyChoice == choice) {
                        guard !didPick else { return }
                        didPick = true
                        HapticsEngine.shared.selection()
                        state.historyChoice = choice
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28, execute: onContinue)
                    }
                }
            }
        } footer: {
            EmptyView()
        }
    }
}

// MARK: - 05 Momentum blockers

struct BlockersScreen: View {
    @Bindable var state: OnboardingState
    let onContinue: () -> Void

    private var echo: String {
        state.historyChoice == "This is my first year" ? "A fresh start. Good." : "Then it’s the system, not you."
    }

    var body: some View {
        OnboardingScaffold {
            ConversationHeader(
                faded: ["How many years have you set the same goals?"],
                echo: echo,
                question: "What usually breaks your momentum?",
                hint: "Select all that apply."
            )
            VStack(spacing: 8) {
                ForEach(Blocker.allCases) { blocker in
                    ChoiceRow(title: blocker.title, symbol: blocker.symbol,
                              isSelected: state.blockers.contains(blocker.rawValue)) {
                        HapticsEngine.shared.selection()
                        if state.blockers.contains(blocker.rawValue) {
                            state.blockers.remove(blocker.rawValue)
                        } else {
                            state.blockers.insert(blocker.rawValue)
                        }
                    }
                }
            }
        } footer: {
            Button(state.blockers.isEmpty ? "None of these" : "Continue", action: onContinue)
                .buttonStyle(.pearl)
        }
    }
}

// MARK: - 08 Goal picker

struct GoalPickerScreen: View {
    @Bindable var state: OnboardingState
    let onContinue: () -> Void

    @State private var isAddingCustom = false
    @State private var customTitle = ""
    @FocusState private var customFocused: Bool

    private var echo: String {
        let blockers = state.blockers
        if blockers.contains(Blocker.tooBig.rawValue) { return "Then we’ll start smaller than feels necessary." }
        if blockers.contains(Blocker.allOrNothing.rawValue) { return "Then one missed day will never spiral." }
        if blockers.contains(Blocker.forgetting.rawValue) { return "Then your cues will do the remembering." }
        if blockers.contains(Blocker.lowEnergy.rawValue) { return "Then every habit gets a 2-minute version." }
        if blockers.contains(Blocker.slowResults.rawValue) { return "Then we’ll count votes, not results." }
        return "Good. Let’s build."
    }

    private var isFull: Bool { state.drafts.count >= OnboardingState.maxGoals }

    var body: some View {
        OnboardingScaffold {
            ConversationHeader(
                faded: ["What usually breaks your momentum?"],
                echo: echo,
                question: "What are you building toward?",
                hint: "Pick up to \(OnboardingState.maxGoals)."
            )
            VStack(spacing: 8) {
                ForEach(GoalPreset.all) { preset in
                    let selected = state.isSelected(preset)
                    ChoiceRow(title: preset.title, symbol: preset.icon, isSelected: selected) {
                        guard selected || !isFull else {
                            HapticsEngine.shared.lowEnergyToggle()
                            return
                        }
                        HapticsEngine.shared.selection()
                        withAnimation(OnePercentMotion.checkIn) { state.toggle(preset) }
                    }
                    .opacity(!selected && isFull ? 0.45 : 1)
                }

                ForEach(state.drafts.filter { $0.presetID == nil }) { draft in
                    ChoiceRow(title: draft.title, symbol: draft.icon, isSelected: true) {
                        HapticsEngine.shared.selection()
                        withAnimation(OnePercentMotion.checkIn) {
                            state.drafts.removeAll { $0.id == draft.id }
                        }
                    }
                }

                if isAddingCustom {
                    HStack(spacing: 8) {
                        TextField("", text: $customTitle, prompt: Text("Your own goal").foregroundColor(OnePercentTheme.dim))
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(OnePercentTheme.pearl)
                            .focused($customFocused)
                            .submitLabel(.done)
                            .onSubmit(addCustom)
                        Button("Add", action: addCustom)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(OnePercentTheme.pearl)
                            .disabled(customTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 52)
                    .obsidianGlass(RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous))
                    .transition(.morph)
                } else if !isFull {
                    Button {
                        HapticsEngine.shared.selection()
                        withAnimation(OnePercentMotion.checkIn) { isAddingCustom = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { customFocused = true }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus")
                                .font(.system(size: 13, weight: .semibold))
                                .frame(width: 28, height: 28)
                            Text("Something else")
                                .font(.system(size: 15, weight: .medium))
                            Spacer()
                        }
                        .foregroundStyle(OnePercentTheme.silver)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 52)
                        .overlay {
                            RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous)
                                .strokeBorder(OnePercentTheme.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle(pressedScale: 0.985))
                }
            }
        } footer: {
            Button(state.drafts.isEmpty ? "Pick at least one" : "Continue · \(state.drafts.count) chosen", action: onContinue)
                .buttonStyle(.pearl)
                .disabled(state.drafts.isEmpty)
        }
    }

    private func addCustom() {
        let title = customTitle
        guard !title.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        HapticsEngine.shared.checkIn()
        withAnimation(OnePercentMotion.checkIn) {
            state.addCustomGoal(title)
            customTitle = ""
            isAddingCustom = false
        }
    }
}
