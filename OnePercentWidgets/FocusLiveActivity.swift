import ActivityKit
import SwiftUI
import WidgetKit

/// Focus Timer on the Lock Screen and in the Dynamic Island.
struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            LockScreenFocusView(context: context)
                .activityBackgroundTint(Color(hex: 0x09090B).opacity(0.92))
                .activitySystemActionForegroundColor(OnePercentTheme.pearl)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.isTwoMinute ? "2 min" : "Focus", systemImage: "timer")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(OnePercentTheme.pearl)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    FocusTimeText(state: context.state)
                        .font(.system(size: 22, weight: .light))
                        .foregroundStyle(OnePercentTheme.pearl)
                        .frame(maxWidth: 90, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(context.attributes.anchorCue) · \(context.attributes.habitTitle)")
                            .font(.system(size: 13))
                            .foregroundStyle(OnePercentTheme.silver)
                            .lineLimit(1)
                        FocusProgress(state: context.state, total: context.attributes.totalSeconds)
                    }
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .foregroundStyle(OnePercentTheme.pearl)
            } compactTrailing: {
                FocusTimeText(state: context.state)
                    .font(.system(size: 13, weight: .medium))
                    .frame(maxWidth: 44)
                    .foregroundStyle(OnePercentTheme.pearl)
            } minimal: {
                Image(systemName: "timer")
                    .foregroundStyle(OnePercentTheme.pearl)
            }
        }
    }
}

private struct LockScreenFocusView: View {
    let context: ActivityViewContext<FocusActivityAttributes>

    var body: some View {
        HStack(spacing: 14) {
            Image("orb_obsidian_unlit")
                .resizable()
                .scaledToFit()
                .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 4) {
                Text(context.attributes.isTwoMinute ? "2-MINUTE VERSION · 1%" : "FOCUS · 1%")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(OnePercentTheme.silver)
                Text(context.attributes.habitTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.pearl)
                    .lineLimit(1)
                FocusProgress(state: context.state, total: context.attributes.totalSeconds)
            }
            FocusTimeText(state: context.state)
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(OnePercentTheme.pearl)
                .frame(maxWidth: 96, alignment: .trailing)
        }
        .padding(16)
    }
}

/// Counts down live while running; shows the frozen time while paused.
private struct FocusTimeText: View {
    let state: FocusActivityAttributes.ContentState

    var body: some View {
        if state.isPaused {
            let seconds = Int(state.remaining.rounded(.up))
            Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
                .monospacedDigit()
        } else {
            Text(timerInterval: Date.now...max(Date.now, state.endDate), countsDown: true)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct FocusProgress: View {
    let state: FocusActivityAttributes.ContentState
    let total: TimeInterval

    var body: some View {
        if state.isPaused {
            ProgressView(value: max(0, total - state.remaining), total: max(total, 1))
                .tint(OnePercentTheme.pearl)
        } else {
            ProgressView(timerInterval: state.endDate.addingTimeInterval(-total)...max(state.endDate, Date.now),
                         countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(OnePercentTheme.pearl)
        }
    }
}
