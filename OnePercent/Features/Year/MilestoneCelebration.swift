import SwiftData
import SwiftUI

/// Watches for newly earned milestones and shows each one once, full screen:
/// the one place a milestone gets its own lit orb.
struct MilestoneCelebration: View {
    let profile: UserProfile
    let engine: MomentumEngine

    @Environment(\.modelContext) private var context
    @State private var showing: MomentumEngine.Milestone?

    private var pending: MomentumEngine.Milestone? {
        engine.milestones.first { $0.isUnlocked && !profile.celebratedMilestones.contains($0.kind.title) }
    }

    var body: some View {
        ZStack {
            Color.clear
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            if let milestone = showing {
                MilestoneUnlockView(milestone: milestone) {
                    profile.celebratedMilestones.append(milestone.kind.title)
                    HabitActions.save(context)
                    withAnimation(OnePercentMotion.navigation) { showing = nil }
                }
                .transition(.opacity.combined(with: .scale(scale: 1.03)))
            }
        }
        .task(id: pending?.id) {
            guard let next = pending, showing == nil else { return }
            // Let the check-in and day-complete moments finish first.
            try? await Task.sleep(for: .seconds(1.1))
            guard !Task.isCancelled else { return }
            HapticsEngine.shared.dayComplete()
            withAnimation(OnePercentMotion.navigation) { showing = next }
        }
    }
}

private struct MilestoneUnlockView: View {
    let milestone: MomentumEngine.Milestone
    let onDone: () -> Void

    @State private var revealed = false

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            ObsidianOrbView(.heroToday, progress: 0, light: 1, pearl: revealed ? 1 : 0) {
                Image(systemName: milestone.kind.symbol)
                    .font(.system(size: 56, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.obsidian.opacity(revealed ? 0.85 : 0))
                    .allowsHitTesting(false)
            }
            .scaleEffect(revealed ? 0.82 : 0.7)

            VStack(spacing: 6) {
                Text("Milestone unlocked").eyebrowStyle()
                Text(milestone.kind.title)
                    .font(.system(size: 36, weight: .regular, design: .serif))
                    .foregroundStyle(OnePercentTheme.pearl)
                Text(milestone.kind.detail)
                    .font(.system(size: 15))
                    .foregroundStyle(OnePercentTheme.silver)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            .opacity(revealed ? 1 : 0)
            .offset(y: revealed ? 0 : 10)

            Spacer()

            Button("Keep going", action: onDone)
                .buttonStyle(.pearl)
                .padding(.horizontal, OnePercentTheme.Spacing.screen)
                .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .hazeBackground(1)
        .onAppear {
            withAnimation(OnePercentMotion.navigation.delay(0.15)) { revealed = true }
        }
    }
}
