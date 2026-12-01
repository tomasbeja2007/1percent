import SwiftUI

// MARK: - 09 Identity

/// Tap each identity to claim it; the orb gathers light as you do.
struct IdentityScreen: View {
    @Bindable var state: OnboardingState
    let onContinue: () -> Void

    @State private var renaming: GoalDraft?
    @State private var renameText = ""

    private var claimed: Int { state.drafts.filter(\.identityClaimed).count }
    private var allClaimed: Bool { !state.drafts.isEmpty && claimed == state.drafts.count }

    var body: some View {
        OnboardingScaffold(
            eyebrow: "Identity first",
            title: "Who are you becoming?",
            subtitle: "Goals are what you want. Identity is who you become. Tap each one to claim it."
        ) {
            ObsidianOrbView(.medallion, progress: Double(claimed) / Double(max(1, state.drafts.count)),
                            light: Double(claimed) / Double(max(1, state.drafts.count)))
                .scaleEffect(1.25)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .animation(OnePercentMotion.checkIn, value: claimed)

            VStack(spacing: 8) {
                ForEach($state.drafts) { $draft in
                    HStack(spacing: 12) {
                        Button {
                            if draft.identityClaimed {
                                HapticsEngine.shared.selection()
                            } else {
                                HapticsEngine.shared.checkIn()
                            }
                            withAnimation(OnePercentMotion.checkIn) { draft.identityClaimed.toggle() }
                        } label: {
                            HStack(spacing: 12) {
                                IconTile(symbol: draft.icon, size: 34, filled: draft.identityClaimed)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("A \(draft.identity)")
                                        .font(.system(size: 19, weight: .regular, design: .serif))
                                        .foregroundStyle(OnePercentTheme.pearl)
                                    Text(draft.title)
                                        .font(.system(size: 12))
                                        .foregroundStyle(OnePercentTheme.silver)
                                }
                                Spacer(minLength: 8)
                                CheckCircle(isOn: draft.identityClaimed, diameter: 20)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle(pressedScale: 0.985))

                        Button {
                            renameText = draft.identity
                            renaming = draft
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(OnePercentTheme.silver)
                                .frame(width: 32, height: 44)
                        }
                        .accessibilityLabel("Rename identity")
                    }
                    .padding(.leading, 12)
                    .padding(.trailing, 6)
                    .frame(minHeight: 58)
                    .background {
                        RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous)
                            .fill(Color.white.opacity(draft.identityClaimed ? 0.075 : 0.035))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous)
                            .strokeBorder(draft.identityClaimed ? OnePercentTheme.pearl.opacity(0.35) : OnePercentTheme.hairline,
                                          lineWidth: 1)
                    }
                }
            }

            Text("Every 1% check-off is a vote for who you’re becoming.")
                .font(.system(size: 13))
                .foregroundStyle(OnePercentTheme.silver)
        } footer: {
            Button(allClaimed ? "Lock in my identity" : "Claim \(state.drafts.count - claimed) more", action: onContinue)
                .buttonStyle(.pearl)
                .disabled(!allClaimed)
        }
        .alert("Who are you becoming?", isPresented: Binding(
            get: { renaming != nil },
            set: { if !$0 { renaming = nil } }
        )) {
            TextField("Runner", text: $renameText)
            Button("Save") {
                let trimmed = renameText.trimmingCharacters(in: .whitespaces)
                if let id = renaming?.id, !trimmed.isEmpty,
                   let index = state.drafts.firstIndex(where: { $0.id == id }) {
                    state.drafts[index].identity = trimmed
                }
                renaming = nil
            }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
    }
}

// MARK: - 10 Tune your daily 1%

struct TuneScreen: View {
    @Bindable var state: OnboardingState
    let onContinue: () -> Void

    @State private var selectedID: UUID?

    private static let timerOptions: [Int?] = [nil, 10, 25, 45]

    private var index: Int {
        state.drafts.firstIndex { $0.id == selectedID } ?? 0
    }

    var body: some View {
        OnboardingScaffold(
            eyebrow: "The 2-minute rule",
            title: "Tune your daily 1%.",
            subtitle: "A normal target, and a 2-minute version for hard days."
        ) {
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(Array(state.drafts.enumerated()), id: \.element.id) { offset, draft in
                        Button {
                            HapticsEngine.shared.selection()
                            withAnimation(OnePercentMotion.checkIn) { selectedID = draft.id }
                        } label: {
                            TagChip(title: draft.title, symbol: draft.icon, isOn: offset == index)
                                .frame(minHeight: 40)
                        }
                        .buttonStyle(.pressable)
                    }
                }
            }
            .scrollIndicators(.hidden)

            if state.drafts.indices.contains(index) {
                editor(for: $state.drafts[index])
                    .id(state.drafts[index].id)
                    .transition(.morph)
            }
        } footer: {
            Button("Looks good · Continue", action: onContinue)
                .buttonStyle(.pearl)
                .disabled(!state.isTuned)
        }
    }

    private func editor(for draft: Binding<GoalDraft>) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(draft.wrappedValue.title)
                    .font(.opTitle)
                    .foregroundStyle(OnePercentTheme.pearl)
                Spacer()
                Text("\(index + 1) of \(state.drafts.count)")
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.silver)
            }

            field(label: "Daily 1% habit", symbol: "repeat", text: draft.habitTitle,
                  prompt: "e.g. Run 10 minutes", options: draft.wrappedValue.habitOptions)

            field(label: "2-minute safety net", symbol: "shield.lefthalf.filled", text: draft.fallback,
                  prompt: "e.g. Put on shoes", options: draft.wrappedValue.fallbackOptions)

            VStack(alignment: .leading, spacing: 8) {
                Label("Focus timer", systemImage: "timer").labelStyle(.titleAndIcon).eyebrowStyle()
                HStack(spacing: 6) {
                    ForEach(Self.timerOptions, id: \.self) { minutes in
                        Button {
                            HapticsEngine.shared.selection()
                            draft.wrappedValue.timerMinutes = minutes
                        } label: {
                            TagChip(title: minutes.map { "\($0) min" } ?? "Off", isOn: draft.wrappedValue.timerMinutes == minutes)
                                .frame(minHeight: 40)
                        }
                        .buttonStyle(.pressable)
                    }
                }
            }

            Text("Both count as one vote toward \(article(draft.wrappedValue.identity)) \(draft.wrappedValue.identity).")
                .font(.system(size: 12))
                .foregroundStyle(OnePercentTheme.silver)
        }
        .padding(16)
        .obsidianCard()
    }

    private func field(label: String, symbol: String, text: Binding<String>, prompt: String, options: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(label, systemImage: symbol).labelStyle(.titleAndIcon).eyebrowStyle()
            TextField("", text: text, prompt: Text(prompt).foregroundColor(OnePercentTheme.dim))
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(OnePercentTheme.pearl)
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.04))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(OnePercentTheme.hairline, lineWidth: 1)
                }
            if !options.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(options, id: \.self) { option in
                            Button {
                                HapticsEngine.shared.selection()
                                text.wrappedValue = option
                            } label: {
                                TagChip(title: option, isOn: text.wrappedValue == option)
                                    .frame(minHeight: 36)
                            }
                            .buttonStyle(.pressable)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func article(_ word: String) -> String {
        guard let first = word.lowercased().first else { return "a" }
        return "aeiou".contains(first) ? "an" : "a"
    }
}

// MARK: - 11 Habit stacking

/// Tiimo-style day timeline: attach each habit to a moment you already have.
struct StackingScreen: View {
    @Bindable var state: OnboardingState
    let onContinue: () -> Void

    private var ordered: [Binding<GoalDraft>] {
        $state.drafts.sorted {
            (AnchorCue.named($0.wrappedValue.anchor)?.defaultMinutes ?? 0)
                < (AnchorCue.named($1.wrappedValue.anchor)?.defaultMinutes ?? 0)
        }
    }

    var body: some View {
        OnboardingScaffold(
            eyebrow: "Habit stacking",
            title: "Attach habits to your day.",
            subtitle: "A habit sticks better when it follows something you already do."
        ) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(ordered, id: \.wrappedValue.id) { $draft in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 0) {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(OnePercentTheme.pearl)
                                .frame(width: 8, height: 8)
                                .padding(.top, 16)
                            Rectangle()
                                .fill(OnePercentTheme.divider)
                                .frame(width: 1)
                                .frame(maxHeight: .infinity)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                IconTile(symbol: draft.icon, size: 30)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(draft.habitTitle)
                                        .font(.opRowTitle)
                                        .foregroundStyle(OnePercentTheme.pearl)
                                    Text(timeLabel(for: draft.anchor))
                                        .font(.system(size: 11))
                                        .monospacedDigit()
                                        .foregroundStyle(OnePercentTheme.silver)
                                }
                            }
                            ScrollView(.horizontal) {
                                HStack(spacing: 6) {
                                    ForEach(AnchorCue.all) { cue in
                                        Button {
                                            HapticsEngine.shared.selection()
                                            withAnimation(OnePercentMotion.navigation) { draft.anchor = cue.title }
                                        } label: {
                                            TagChip(title: cue.title, symbol: cue.symbol, isOn: draft.anchor == cue.title)
                                                .frame(minHeight: 36)
                                        }
                                        .buttonStyle(.pressable)
                                    }
                                }
                            }
                            .scrollIndicators(.hidden)
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
        } footer: {
            Button("Continue", action: onContinue)
                .buttonStyle(.pearl)
        }
    }

    private func timeLabel(for anchor: String) -> String {
        guard let cue = AnchorCue.named(anchor) else { return anchor }
        return "\(TimeSlot.label(cue.defaultMinutes)) · \(cue.title.lowercased())"
    }
}

// MARK: - 12 Never miss twice

/// Exactly seven days, Monday to Sunday: three votes, one protected grace
/// day, then the bounce back that keeps the streak intact.
struct NeverMissTwiceScreen: View {
    let onContinue: () -> Void

    private enum DayState { case done, grace, bounce, upcoming }

    private let states: [DayState] = [.done, .done, .done, .grace, .bounce, .done, .upcoming]
    @State private var shown = 0

    /// Monday-first single letters, from the user's own locale.
    private var letters: [String] {
        let symbols = Calendar.current.veryShortStandaloneWeekdaySymbols
        return (0..<7).map { symbols[($0 + 1) % 7] }
    }

    var body: some View {
        OnboardingScaffold(
            eyebrow: "Never miss twice",
            title: "One missed day never ruins your streak.",
            subtitle: "Missing once is an accident. Missing twice is the start of a new habit."
        ) {
            VStack(spacing: 14) {
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(0..<7, id: \.self) { index in
                        dayTile(index)
                            .offset(y: -CGFloat(sin(Double(index) / 6 * .pi)) * 26)
                            .opacity(index < shown ? 1 : 0)
                            .scaleEffect(index < shown ? 1 : 0.8)
                    }
                }
                .frame(height: 150, alignment: .bottom)

                HStack {
                    callout("Grace day", "Protected")
                    Spacer()
                    callout("Bounce back", "Streak intact")
                }
            }
            .padding(16)
            .obsidianCard()

            Text("1% protects your bounce-back and nudges you before a slip becomes a break.")
                .font(.system(size: 13))
                .foregroundStyle(OnePercentTheme.silver)
        } footer: {
            Button("Continue", action: onContinue)
                .buttonStyle(.pearl)
        }
        .task {
            for index in 1...7 {
                try? await Task.sleep(for: .milliseconds(140))
                withAnimation(OnePercentMotion.checkIn) { shown = index }
                if states[index - 1] == .grace || states[index - 1] == .bounce {
                    HapticsEngine.shared.selection()
                }
            }
        }
    }

    private func dayTile(_ index: Int) -> some View {
        let state = states[index]
        return VStack(spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(state == .done || state == .bounce ? AnyShapeStyle(OnePercentTheme.pearlFill)
                                                             : AnyShapeStyle(Color.white.opacity(0.05)))
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(state == .grace ? OnePercentTheme.pearl.opacity(0.8)
                                                  : (state == .upcoming ? OnePercentTheme.hairline : Color.clear),
                                  style: StrokeStyle(lineWidth: 1.2, dash: state == .grace ? [3, 3] : []))
                Image(systemName: state == .grace ? "shield.lefthalf.filled" : "checkmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(state == .grace ? OnePercentTheme.pearl : OnePercentTheme.obsidian)
                    .opacity(state == .upcoming ? 0 : 1)
            }
            .frame(width: 38, height: 38)
            .shadow(color: .white.opacity(state == .grace || state == .bounce ? 0.35 : 0), radius: 8)

            Text(letters[index])
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(OnePercentTheme.silver)
        }
        .frame(maxWidth: .infinity)
    }

    private func callout(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).eyebrowStyle(OnePercentTheme.pearl)
            Text(detail).font(.system(size: 12)).foregroundStyle(OnePercentTheme.silver)
        }
    }
}

// MARK: - 13 Smart reminders

struct RemindersScreen: View {
    @Bindable var state: OnboardingState
    let onContinue: () -> Void

    @State private var isRequesting = false

    private var preview: (cue: String, identity: String) {
        let first = state.drafts.min {
            (AnchorCue.named($0.anchor)?.defaultMinutes ?? 0) < (AnchorCue.named($1.anchor)?.defaultMinutes ?? 0)
        }
        return (first?.anchor ?? "After waking up", first.map { "a \($0.identity)" } ?? "who you’re becoming")
    }

    var body: some View {
        OnboardingScaffold(
            eyebrow: "Daily rhythm",
            title: "When should we remind you?",
            subtitle: "A morning cue, and a streak guard before midnight only if you haven’t voted yet."
        ) {
            lockScreen
            VStack(spacing: 0) {
                timeRow("Morning cue", symbol: "sunrise", minutes: $state.morningMinutes)
                Rectangle().fill(OnePercentTheme.divider).frame(height: 1).padding(.leading, 52)
                timeRow("Streak guard", symbol: "shield.lefthalf.filled", minutes: $state.eveningMinutes)
            }
            .padding(.horizontal, 12)
            .obsidianCard()
        } footer: {
            VStack(spacing: 4) {
                Button(isRequesting ? "Asking…" : "Enable reminders") {
                    isRequesting = true
                    Task {
                        state.remindersEnabled = await ReminderScheduler.requestAuthorization()
                        isRequesting = false
                        onContinue()
                    }
                }
                .buttonStyle(.pearl)
                .disabled(isRequesting)
                Button("Maybe later") {
                    state.remindersEnabled = false
                    onContinue()
                }
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(OnePercentTheme.silver)
                .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }

    private var lockScreen: some View {
        TimelineView(.everyMinute) { context in
            VStack(spacing: 2) {
                Text(context.date.formatted(.dateTime.weekday(.wide).month().day()))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(OnePercentTheme.silver)
                Text(context.date.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 46, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.pearl)
                HStack(alignment: .top, spacing: 10) {
                    Text("1%")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(OnePercentTheme.obsidian)
                        .frame(width: 26, height: 26)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(OnePercentTheme.pearlFill))
                    VStack(alignment: .leading, spacing: 1) {
                        HStack {
                            Text("1%").font(.system(size: 12, weight: .semibold))
                            Spacer()
                            Text("now").font(.system(size: 11)).foregroundStyle(OnePercentTheme.silver)
                        }
                        Text("\(preview.cue). Cast your first vote for \(preview.identity)?")
                            .font(.system(size: 12))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(OnePercentTheme.pearl)
                }
                .padding(10)
                .background {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .environment(\.colorScheme, .dark)
                }
                .padding(.top, 14)
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0x1A1A1F), OnePercentTheme.obsidian],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .strokeBorder(OnePercentTheme.hairline, lineWidth: 1)
                    }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Notification preview")
    }

    private func timeRow(_ title: String, symbol: String, minutes: Binding<Int>) -> some View {
        HStack(spacing: 12) {
            IconTile(symbol: symbol, size: 30)
            Text(title)
                .font(.opRowTitle)
                .foregroundStyle(OnePercentTheme.pearl)
            Spacer()
            DatePicker(
                title,
                selection: Binding(
                    get: { TimeSlot.date(for: minutes.wrappedValue) },
                    set: { minutes.wrappedValue = TimeSlot.minutes(from: $0) }
                ),
                displayedComponents: .hourAndMinute
            )
            .labelsHidden()
            .tint(OnePercentTheme.pearl)
        }
        .frame(minHeight: 54)
    }
}

// MARK: - 14 Building your system

struct BuildingScreen: View {
    @Bindable var state: OnboardingState
    let onContinue: () -> Void

    @State private var done = 0

    private var steps: [String] {
        let count = state.drafts.count
        return [
            "Mapping \(count) daily 1% habit\(count == 1 ? "" : "s")",
            "Setting 2-minute safety nets",
            "Calibrating Never Miss Twice",
            "Calculating your 12-month forecast"
        ]
    }

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            ObsidianOrbView(.heroToday, progress: Double(done) / 4, light: Double(done) / 4, interactive: false) {
                Text("\(done * 25)%")
                    .font(.opNumber(48))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.pearl)
                    .contentTransition(.numericText(value: Double(done)))
            }
            .scaleEffect(0.8)
            .frame(height: 190)

            Text("Building your 1% system, \(state.firstName)…")
                .font(.system(size: 20, weight: .regular, design: .serif))
                .foregroundStyle(OnePercentTheme.pearl)
                .multilineTextAlignment(.center)

            VStack(spacing: 0) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(spacing: 12) {
                        ZStack {
                            CheckCircle(isOn: index < done, diameter: 20)
                            if index == done {
                                ProgressView().controlSize(.mini).tint(OnePercentTheme.silver)
                            }
                        }
                        .frame(width: 22)
                        Text(step)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(index < done ? OnePercentTheme.pearl : OnePercentTheme.silver)
                        Spacer()
                    }
                    .frame(minHeight: 40)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .obsidianCard()
            .padding(.horizontal, OnePercentTheme.Spacing.screen)

            Spacer()
        }
        .animation(OnePercentMotion.checkIn, value: done)
        .task {
            for index in 1...4 {
                try? await Task.sleep(for: .milliseconds(720))
                guard !Task.isCancelled else { return }
                done = index
                HapticsEngine.shared.selection()
            }
            try? await Task.sleep(for: .milliseconds(520))
            guard !Task.isCancelled else { return }
            HapticsEngine.shared.checkIn()
            onContinue()
        }
    }
}

// MARK: - 16 Sign your commitment

struct PactScreen: View {
    @Bindable var state: OnboardingState
    let onContinue: () -> Void

    private var canSeal: Bool { state.signatureLength > 40 }

    var body: some View {
        OnboardingScaffold(
            title: "Sign your commitment.",
            subtitle: "A quiet promise to show up 1% every day."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("1% Personal Pact").eyebrowStyle()
                    Spacer()
                    Text(Date.now.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(size: 11))
                        .foregroundStyle(OnePercentTheme.dim)
                }
                Text("I, \(state.firstName), commit to showing up 1% every day, using my 2-minute safety net on hard days and never missing twice.")
                    .font(.system(size: 19, weight: .regular, design: .serif))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .fixedSize(horizontal: false, vertical: true)
                Rectangle().fill(OnePercentTheme.divider).frame(height: 1)
                SignatureCanvas(strokes: $state.strokes)
                    .frame(height: 120)
                HStack {
                    Text("Sign with your finger")
                    Spacer()
                    Button("Clear") {
                        HapticsEngine.shared.selection()
                        withAnimation(OnePercentMotion.checkIn) { state.strokes.removeAll() }
                    }
                    .foregroundStyle(OnePercentTheme.pearl)
                    .disabled(state.strokes.isEmpty)
                    .frame(minHeight: 32)
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(OnePercentTheme.silver)
            }
            .padding(18)
            .background {
                ChamferedRectangle(cut: 14)
                    .fill(LinearGradient(colors: [Color(hex: 0x17171B), Color(hex: 0x0D0D10)],
                                         startPoint: .top, endPoint: .bottom))
            }
            .overlay {
                ChamferedRectangle(cut: 14)
                    .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0.06)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing),
                                  lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.6), radius: 24, y: 12)
        } footer: {
            Button("Seal my 1% pact") {
                HapticsEngine.shared.dayComplete()
                onContinue()
            }
            .buttonStyle(.pearl)
            .disabled(!canSeal)
            .animation(OnePercentMotion.checkIn, value: canSeal)
        }
    }
}

/// A rectangle with its four corners cut at 45°, like a cut glass card.
struct ChamferedRectangle: InsettableShape {
    var cut: CGFloat
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let c = min(cut, r.width / 2, r.height / 2)
        var path = Path()
        path.move(to: CGPoint(x: r.minX + c, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY + c))
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
        path.addLine(to: CGPoint(x: r.maxX - c, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY - c))
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> ChamferedRectangle {
        var copy = self
        copy.inset += amount
        return copy
    }
}
