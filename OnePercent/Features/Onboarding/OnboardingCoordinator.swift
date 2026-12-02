import SwiftData
import SwiftUI

/// The 17 onboarding screens, in order.
enum OnboardingStep: Int, CaseIterable {
    case welcome, name, age, history, blockers, cliff, plateau, goals, identity,
         tune, stacking, neverMissTwice, reminders, building, trajectory, pact, paywall

    /// Welcome, the system build and the paywall run without the top bar.
    var showsChrome: Bool {
        self != .welcome && self != .building && self != .paywall
    }

    var next: OnboardingStep? { OnboardingStep(rawValue: rawValue + 1) }
    var previous: OnboardingStep? { OnboardingStep(rawValue: rawValue - 1) }
}

/// Runs onboarding: thin progress bar, back navigation, a directional slide
/// on the navigation spring, and one draft `OnboardingState` that is written
/// to SwiftData in a single save when the paywall closes.
struct OnboardingCoordinator: View {
    @Environment(\.modelContext) private var context
    @State private var state: OnboardingState
    @State private var step: OnboardingStep
    @State private var isForward = true

    init(startAt step: OnboardingStep = .welcome, state: OnboardingState = OnboardingState()) {
        _step = State(initialValue: step)
        _state = State(initialValue: state)
    }

    var body: some View {
        VStack(spacing: 0) {
            if step.showsChrome {
                topBar
                    .transition(.opacity)
            }

            ZStack {
                screen(for: step)
                    .id(step)
                    .transition(.asymmetric(
                        insertion: .offset(x: isForward ? 36 : -36).combined(with: .opacity),
                        removal: .offset(x: isForward ? -36 : 36).combined(with: .opacity)
                    ))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .hazeBackground(step == .building || step == .pact ? 0.6 : 0.2)
        .preferredColorScheme(.dark)
    }

    private var topBar: some View {
        let total = Double(OnboardingStep.allCases.count - 1)
        return HStack(spacing: 6) {
            Button(action: back) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Back")

            PearlProgressBar(progress: Double(step.rawValue) / total)
                .frame(height: 3)
                .animation(OnePercentMotion.navigation, value: step)
                .padding(.trailing, 50)
        }
        .padding(.horizontal, 6)
    }

    @ViewBuilder
    private func screen(for step: OnboardingStep) -> some View {
        switch step {
        case .welcome: WelcomeScreen(onContinue: advance)
        case .name: NameScreen(state: state, onContinue: advance)
        case .age: AgeScreen(state: state, onContinue: advance)
        case .history: HistoryScreen(state: state, onContinue: advance)
        case .blockers: BlockersScreen(state: state, onContinue: advance)
        case .cliff: CliffChartScreen(onContinue: advance)
        case .plateau: PlateauChartScreen(onContinue: advance)
        case .goals: GoalPickerScreen(state: state, onContinue: advance)
        case .identity: IdentityScreen(state: state, onContinue: advance)
        case .tune: TuneScreen(state: state, onContinue: advance)
        case .stacking: StackingScreen(state: state, onContinue: advance)
        case .neverMissTwice: NeverMissTwiceScreen(onContinue: advance)
        case .reminders: RemindersScreen(state: state, onContinue: advance)
        case .building: BuildingScreen(state: state, onContinue: advance)
        case .trajectory: TrajectoryScreen(state: state, onContinue: advance)
        case .pact: PactScreen(state: state, onContinue: advance)
        case .paywall: PaywallView(state: state, onFinish: finish)
        }
    }

    // MARK: Navigation

    private func advance() {
        guard let next = step.next else { return }
        go(to: next, forward: true)
    }

    private func back() {
        HapticsEngine.shared.selection()
        guard var previous = step.previous else { return }
        // Skip the automatic build screen when walking back.
        if previous == .building, let earlier = previous.previous { previous = earlier }
        go(to: previous, forward: false)
    }

    private func go(to target: OnboardingStep, forward: Bool) {
        // Set the direction first so the outgoing screen leaves the right way.
        isForward = forward
        DispatchQueue.main.async {
            withAnimation(OnePercentMotion.navigation) { step = target }
        }
    }

    /// Writes the whole system in one save. RootView then switches to Today (Day 1).
    private func finish() {
        HapticsEngine.shared.dayComplete()
        withAnimation(OnePercentMotion.navigation) {
            state.commit(into: context)
        }
    }
}

// MARK: - Shared onboarding pieces

/// Header, scrollable content and a pinned footer.
struct OnboardingScaffold<Content: View, Footer: View>: View {
    var eyebrow: String?
    var title: String?
    var subtitle: String?
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if eyebrow != nil || title != nil || subtitle != nil {
                        VStack(alignment: .leading, spacing: 6) {
                            if let eyebrow { Text(eyebrow).eyebrowStyle() }
                            if let title {
                                Text(title)
                                    .font(.system(size: 27, weight: .regular, design: .serif))
                                    .foregroundStyle(OnePercentTheme.pearl)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if let subtitle {
                                Text(subtitle)
                                    .font(.system(size: 14))
                                    .foregroundStyle(OnePercentTheme.silver)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    content
                }
                .padding(.top, 8)
                .padding(.bottom, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)

            footer
                .padding(.top, 8)
                .padding(.bottom, 8)
        }
        .padding(.horizontal, OnePercentTheme.Spacing.screen)
    }
}

/// Opal-style conversation: a small orb, earlier lines fading upward, the
/// last answer echoed in serif, then the new question.
struct ConversationHeader: View {
    var faded: [String] = []
    var echo: String?
    let question: String
    var hint: String?
    var orbLight: Double = 0.35

    @State private var showsEcho = false
    @State private var showsQuestion = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ObsidianOrbView(.medallion, progress: 0, light: orbLight)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 8)

            ForEach(Array(faded.enumerated()), id: \.offset) { index, line in
                Text(line)
                    .font(.system(size: 15))
                    .foregroundStyle(OnePercentTheme.pearl.opacity(index == faded.count - 1 ? 0.3 : 0.15))
            }

            if let echo {
                Text(echo)
                    .font(.system(size: 22, weight: .regular, design: .serif))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .shadow(color: .white.opacity(0.3), radius: 12)
                    .opacity(showsEcho ? 1 : 0)
                    .offset(y: showsEcho ? 0 : 6)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(question)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .fixedSize(horizontal: false, vertical: true)
                if let hint {
                    Text(hint)
                        .font(.system(size: 13))
                        .foregroundStyle(OnePercentTheme.silver)
                }
            }
            .opacity(showsQuestion ? 1 : 0)
            .offset(y: showsQuestion ? 0 : 6)
        }
        .onAppear {
            withAnimation(OnePercentMotion.navigation.delay(0.15)) { showsEcho = true }
            withAnimation(OnePercentMotion.navigation.delay(echo == nil ? 0.15 : 0.55)) { showsQuestion = true }
        }
    }
}

/// A compact answer row: optional icon tile, title, optional subtitle and a check.
struct ChoiceRow: View {
    let title: String
    var symbol: String?
    var subtitle: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if let symbol {
                    IconTile(symbol: symbol, size: 28, filled: isSelected)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(OnePercentTheme.pearl)
                        .multilineTextAlignment(.leading)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(OnePercentTheme.silver)
                    }
                }
                Spacer(minLength: 8)
                CheckCircle(isOn: isSelected, diameter: 20)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 52)
            .background {
                RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous)
                    .fill(Color.white.opacity(isSelected ? 0.075 : 0.035))
            }
            .overlay {
                RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous)
                    .strokeBorder(isSelected ? OnePercentTheme.pearl.opacity(0.35) : OnePercentTheme.hairline, lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.985))
        .animation(OnePercentMotion.checkIn, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
