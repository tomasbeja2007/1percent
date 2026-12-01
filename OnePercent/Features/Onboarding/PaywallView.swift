import StoreKit
import SwiftUI

/// Screen 17: the free-trial timeline (Opal) with two side-by-side plans
/// (Tiimo), live prices from the App Store, restore, and a soft close.
/// Whichever way it closes, the onboarding draft is committed and Today opens on Day 1.
struct PaywallView: View {
    @Bindable var state: OnboardingState
    let onFinish: () -> Void

    @Environment(PurchaseManager.self) private var purchases
    @State private var selectedID = PurchaseManager.yearlyID
    @State private var message: String?

    private var selected: Product? {
        purchases.products.first { $0.id == selectedID }
    }

    private var trialDays: Int? {
        selected.flatMap { purchases.trialDays(for: $0) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Restore") { restore() }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(OnePercentTheme.silver)
                    .frame(minWidth: 44, minHeight: 44)
                    .disabled(purchases.isWorking)
                Spacer()
                Button {
                    HapticsEngine.shared.selection()
                    onFinish()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.silver)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Not now")
            }
            .padding(.horizontal, 8)

            ScrollView {
                VStack(spacing: 18) {
                    ObsidianOrbView(.heroToday, progress: 1, light: 1)
                        .scaleEffect(0.42)
                        .frame(width: 96, height: 96)

                    VStack(spacing: 8) {
                        Text(trialDays == nil ? "Make your 1% permanent." : "Start your 1% free.")
                            .font(.system(size: 28, weight: .regular, design: .serif))
                            .foregroundStyle(OnePercentTheme.pearl)
                            .multilineTextAlignment(.center)
                        if !state.firstName.isEmpty {
                            TagChip(title: "\(state.firstName)’s pact · sealed", symbol: "checkmark.seal")
                        }
                    }

                    timeline

                    plans
                }
                .padding(.horizontal, OnePercentTheme.Spacing.screen)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: 6) {
                if let message {
                    Text(message)
                        .font(.system(size: 12))
                        .foregroundStyle(OnePercentTheme.silver)
                        .multilineTextAlignment(.center)
                }
                Button {
                    buy()
                } label: {
                    if purchases.isWorking {
                        ProgressView().tint(OnePercentTheme.obsidian)
                    } else {
                        Text(trialDays.map { "Start \($0)-day free trial" } ?? "Subscribe")
                    }
                }
                .buttonStyle(.pearl)
                .disabled(selected == nil || purchases.isWorking)

                Text(footnote)
                    .font(.system(size: 11))
                    .foregroundStyle(OnePercentTheme.dim)
                    .multilineTextAlignment(.center)
                Link("Terms of Use", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(OnePercentTheme.silver)
            }
            .padding(.horizontal, OnePercentTheme.Spacing.screen)
            .padding(.bottom, 6)
        }
        .task {
            if purchases.loadState != .loaded { await purchases.load() }
        }
    }

    private var footnote: String {
        guard let selected else { return "Cancel anytime in Settings." }
        let renewal = selected.id == PurchaseManager.yearlyID ? "year" : "month"
        if let days = trialDays {
            return "No payment due now. Then \(selected.displayPrice) per \(renewal) after \(days) days. Cancel anytime."
        }
        return "\(selected.displayPrice) per \(renewal). Renews automatically. Cancel anytime in Settings."
    }

    // MARK: Timeline

    private var timeline: some View {
        let days = trialDays ?? 7
        let rows: [(symbol: String, title: String, detail: String)] = trialDays == nil
            ? [
                ("lock.open", "Today", "Every goal, 2-minute safety nets and your 12-month journey."),
                ("bell", "Every morning", "Your cue, and a streak guard before midnight."),
                ("arrow.uturn.backward", "Anytime", "Cancel in Settings with one tap.")
            ]
            : [
                ("lock.open", "Today", "Every goal, 2-minute safety nets and your 12-month journey."),
                ("bell", "Day \(max(1, days - 2))", "We remind you before your trial ends."),
                ("calendar", "Day \(days)", "Your plan starts. Cancel anytime in one tap.")
            ]

        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 0) {
                        IconTile(symbol: row.symbol, size: 28, filled: index == 0)
                        if index < rows.count - 1 {
                            Rectangle().fill(OnePercentTheme.divider).frame(width: 1, height: 18)
                        }
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(row.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(OnePercentTheme.pearl)
                        Text(row.detail)
                            .font(.system(size: 12))
                            .foregroundStyle(OnePercentTheme.silver)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 4)
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(14)
        .obsidianCard()
    }

    // MARK: Plans

    @ViewBuilder
    private var plans: some View {
        switch purchases.loadState {
        case .idle, .loading:
            ProgressView()
                .tint(OnePercentTheme.silver)
                .frame(maxWidth: .infinity, minHeight: 96)
        case .failed:
            VStack(spacing: 8) {
                Text("Plans couldn’t load. Check your connection.")
                    .font(.system(size: 13))
                    .foregroundStyle(OnePercentTheme.silver)
                Button("Try again") { Task { await purchases.load() } }
                    .buttonStyle(.glow)
            }
        case .loaded:
            HStack(spacing: 10) {
                if let yearly = purchases.yearly {
                    planCard(yearly, title: "Yearly", badge: "Best value",
                             detail: perMonth(yearly).map { "\($0)/mo" } ?? "Billed yearly")
                }
                if let monthly = purchases.monthly {
                    planCard(monthly, title: "Monthly", badge: nil, detail: "Billed monthly")
                }
            }
        }
    }

    private func planCard(_ product: Product, title: String, badge: String?, detail: String) -> some View {
        let isSelected = product.id == selectedID
        return Button {
            HapticsEngine.shared.selection()
            withAnimation(OnePercentMotion.checkIn) { selectedID = product.id }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.silver)
                    Spacer()
                    if let badge {
                        Text(badge)
                            .font(.system(size: 9, weight: .bold))
                            .textCase(.uppercase)
                            .foregroundStyle(OnePercentTheme.obsidian)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(OnePercentTheme.pearl))
                    }
                }
                Text(product.displayPrice)
                    .font(.opNumber(24))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.pearl)
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(OnePercentTheme.silver)
                if purchases.trialDays(for: product) != nil {
                    Text("Free trial")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.pearl.opacity(0.85))
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
            .background {
                RoundedRectangle(cornerRadius: OnePercentTheme.Radius.card, style: .continuous)
                    .fill(Color.white.opacity(isSelected ? 0.075 : 0.035))
            }
            .overlay {
                RoundedRectangle(cornerRadius: OnePercentTheme.Radius.card, style: .continuous)
                    .strokeBorder(isSelected ? OnePercentTheme.pearl.opacity(0.6) : OnePercentTheme.hairline,
                                  lineWidth: isSelected ? 1.5 : 1)
            }
        }
        .buttonStyle(PressableStyle(pressedScale: 0.98))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func perMonth(_ product: Product) -> String? {
        guard product.subscription?.subscriptionPeriod.unit == .year else { return nil }
        return (product.price / 12).formatted(product.priceFormatStyle)
    }

    // MARK: Actions

    private func buy() {
        guard let product = selected else { return }
        message = nil
        Task {
            switch await purchases.purchase(product) {
            case .purchased(let days):
                if let days { await ReminderScheduler.scheduleTrialReminder(trialDays: days) }
                onFinish()
            case .pending:
                message = "Your purchase is waiting for approval. You can start now; it unlocks when approved."
            case .cancelled:
                break
            case .failed:
                message = "The purchase didn’t go through. Nothing was charged."
            }
        }
    }

    private func restore() {
        message = nil
        Task {
            if await purchases.restore() {
                onFinish()
            } else {
                message = "No active subscription found for this Apple ID."
            }
        }
    }
}
