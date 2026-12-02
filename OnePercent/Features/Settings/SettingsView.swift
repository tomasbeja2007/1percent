import StoreKit
import SwiftData
import SwiftUI
import UserNotifications

/// Settings: your name and Day 1, reminders, your subscription, your sealed
/// pact, and starting over.
struct SettingsView: View {
    @Bindable var profile: UserProfile

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(PurchaseManager.self) private var purchases

    @State private var reminderMessage: String?
    @State private var isManagingSubscription = false
    @State private var isShowingPlans = false
    @State private var restoreMessage: String?
    @State private var isConfirmingReset = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    you
                    reminders
                    subscription
                    pact
                    about
                    startOver
                }
                .padding(.horizontal, OnePercentTheme.Spacing.screen)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .hazeBackground()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        HabitActions.save(context)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(OnePercentTheme.pearl)
                }
            }
        }
        .preferredColorScheme(.dark)
        .manageSubscriptionsSheet(isPresented: $isManagingSubscription)
        .sheet(isPresented: $isShowingPlans) {
            PlansSheet(name: profile.name)
        }
        .task {
            if purchases.loadState == .idle { await purchases.load() }
        }
    }

    // MARK: Sections

    private var you: some View {
        group("You") {
            row(symbol: "person") {
                TextField("", text: $profile.name, prompt: Text("Your name").foregroundColor(OnePercentTheme.dim))
                    .font(.opRowTitle)
                    .foregroundStyle(OnePercentTheme.pearl)
                    .textContentType(.givenName)
                    .submitLabel(.done)
            }
            divider
            row(symbol: "calendar") {
                Text("Day 1")
                    .font(.opRowTitle)
                    .foregroundStyle(OnePercentTheme.pearl)
                Spacer()
                Text(profile.startDate.formatted(date: .abbreviated, time: .omitted))
                    .font(.system(size: 13))
                    .foregroundStyle(OnePercentTheme.silver)
            }
        }
    }

    private var reminders: some View {
        group("Reminders", footer: reminderMessage) {
            row(symbol: "bell") {
                Toggle("Daily reminders", isOn: Binding(
                    get: { profile.remindersEnabled },
                    set: { setReminders($0) }
                ))
                .font(.opRowTitle)
                .foregroundStyle(OnePercentTheme.pearl)
                .tint(OnePercentTheme.silver)
            }
            divider
            timeRow("Morning cue", symbol: "sunrise", minutes: $profile.morningReminderMinutes)
            divider
            timeRow("Streak guard", symbol: "shield.lefthalf.filled", minutes: $profile.eveningReminderMinutes)
        }
    }

    private var subscription: some View {
        group("Subscription", footer: restoreMessage) {
            row(symbol: purchases.isSubscribed ? "checkmark.seal.fill" : "seal") {
                Text(purchases.isSubscribed ? "1% Pro is active" : "Free")
                    .font(.opRowTitle)
                    .foregroundStyle(OnePercentTheme.pearl)
                Spacer()
                if !purchases.isSubscribed {
                    Button("See plans") { isShowingPlans = true }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.pearl)
                }
            }
            divider
            button("Manage subscription", symbol: "creditcard") {
                isManagingSubscription = true
            }
            divider
            button(purchases.isWorking ? "Restoring…" : "Restore purchases", symbol: "arrow.clockwise") {
                Task {
                    let restored = await purchases.restore()
                    restoreMessage = restored ? "Restored. 1% Pro is active." : "No active subscription found for this Apple ID."
                }
            }
        }
    }

    @ViewBuilder
    private var pact: some View {
        if let data = profile.signatureData,
           let strokes = try? JSONDecoder().decode([[CGPoint]].self, from: data),
           !strokes.isEmpty {
            group("Your pact") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("I, \(profile.name.isEmpty ? "me" : profile.name), commit to showing up 1% every day, using my 2-minute safety net on hard days and never missing twice.")
                        .font(.system(size: 15, weight: .regular, design: .serif))
                        .foregroundStyle(OnePercentTheme.pearl)
                        .fixedSize(horizontal: false, vertical: true)
                    SignaturePath(strokes: strokes)
                        .stroke(OnePercentTheme.pearl, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .shadow(color: .white.opacity(0.4), radius: 3)
                        .frame(height: 120)
                        .accessibilityLabel("Your signature")
                    Text("Sealed \(profile.startDate.formatted(date: .long, time: .omitted))")
                        .font(.system(size: 11))
                        .foregroundStyle(OnePercentTheme.dim)
                }
                .padding(.vertical, 12)
            }
        }
    }

    private var about: some View {
        group("About") {
            row(symbol: "info.circle") {
                Text("Version")
                    .font(.opRowTitle)
                    .foregroundStyle(OnePercentTheme.pearl)
                Spacer()
                Text(Self.version)
                    .font(.system(size: 13))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.silver)
            }
            divider
            Link(destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!) {
                row(symbol: "doc.text") {
                    Text("Terms of Use")
                        .font(.opRowTitle)
                        .foregroundStyle(OnePercentTheme.pearl)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.dim)
                }
            }
        }
    }

    private var startOver: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title: "Start over")
            Text("Deletes your goals, habits, history and pact from this iPhone, then starts onboarding again. Your subscription isn’t affected.")
                .font(.system(size: 12))
                .foregroundStyle(OnePercentTheme.silver)
            HoldButton(title: "Hold to erase everything", duration: 1.2) {
                eraseEverything()
            }
        }
    }

    // MARK: Building blocks

    private func group<Content: View>(_ title: String, footer: String? = nil,
                                      @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title: title)
            VStack(spacing: 0) { content() }
                .padding(.horizontal, 12)
                .obsidianCard()
            if let footer {
                Text(footer)
                    .font(.system(size: 12))
                    .foregroundStyle(OnePercentTheme.silver)
            }
        }
    }

    private func row<Content: View>(symbol: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            IconTile(symbol: symbol, size: 28)
            content()
        }
        .frame(minHeight: 52)
    }

    private func button(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            HapticsEngine.shared.selection()
            action()
        } label: {
            row(symbol: symbol) {
                Text(title)
                    .font(.opRowTitle)
                    .foregroundStyle(OnePercentTheme.pearl)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.dim)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var divider: some View {
        Rectangle().fill(OnePercentTheme.divider).frame(height: 1).padding(.leading, 40)
    }

    private func timeRow(_ title: String, symbol: String, minutes: Binding<Int>) -> some View {
        row(symbol: symbol) {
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
        }
        .opacity(profile.remindersEnabled ? 1 : 0.45)
        .disabled(!profile.remindersEnabled)
    }

    // MARK: Actions

    private func setReminders(_ isOn: Bool) {
        guard isOn else {
            profile.remindersEnabled = false
            reminderMessage = nil
            HabitActions.save(context)
            return
        }
        Task {
            let granted = await ReminderScheduler.requestAuthorization()
            profile.remindersEnabled = granted
            reminderMessage = granted ? nil : "Notifications are off for 1%. Turn them on in the Settings app, then try again."
            HabitActions.save(context)
        }
    }

    private func eraseEverything() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                HabitActions.eraseAll(in: context)
            }
        }
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}

/// The plans from Settings, for people who closed the onboarding paywall.
private struct PlansSheet: View {
    let name: String

    @Environment(\.dismiss) private var dismiss
    @State private var state = OnboardingState()

    var body: some View {
        PaywallView(state: state) { dismiss() }
            .hazeBackground()
            .preferredColorScheme(.dark)
            .onAppear { state.name = name }
    }
}
