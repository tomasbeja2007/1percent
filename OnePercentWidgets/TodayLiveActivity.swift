import ActivityKit
import SwiftUI
import WidgetKit

/// Today on the Lock Screen and in the Dynamic Island. Quiet by design: no
/// timers, no urgency colours. The horizon line rises with what's been kept.
struct TodayLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TodayActivityAttributes.self) { context in
            LockScreenActivityView(state: context.state)
                .activityBackgroundTint(Theme.canvas)
                .activitySystemActionForegroundColor(Theme.apricot)
                .widgetURL(SharedStore.todayURL)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    SunGlyph(fraction: context.state.fraction)
                        .frame(width: 34, height: 24)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(context.state.kept) of \(context.state.scheduled)")
                        .font(.system(size: 14, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.ivory)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(context.state.rows.prefix(3)) { ActivityRow(row: $0) }
                        HorizonLine(fraction: context.state.fraction)
                            .frame(height: 14)
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                SunGlyph(fraction: context.state.fraction)
                    .frame(width: 20, height: 16)
            } compactTrailing: {
                Text("\(context.state.remaining)")
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Theme.apricot)
                    .accessibilityLabel("\(context.state.remaining) open")
            } minimal: {
                SunGlyph(fraction: context.state.fraction)
                    .frame(width: 18, height: 14)
            }
            .widgetURL(SharedStore.todayURL)
            .keylineTint(Theme.apricot)
        }
    }
}

private struct LockScreenActivityView: View {
    let state: TodayActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("One Percent")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.lavender)
                Spacer()
                Text(state.remaining == 0 ? "You showed up today." : "\(state.kept) of \(state.scheduled) kept")
                    .font(.system(size: 13).monospacedDigit())
                    .foregroundStyle(Theme.ivory)
            }
            ForEach(state.rows.prefix(3)) { ActivityRow(row: $0) }
            HorizonLine(fraction: state.fraction)
                .frame(height: 16)
        }
        .padding(16)
    }
}

private struct ActivityRow: View {
    let row: TodayActivityAttributes.ContentState.Row

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                if row.kept {
                    Circle().fill(Theme.apricot)
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Theme.onApricot)
                } else {
                    Circle().strokeBorder(Theme.lavender.opacity(0.7), lineWidth: 1.5)
                }
            }
            .frame(width: 16, height: 16)
            .accessibilityHidden(true)
            Text(row.title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(row.kept ? Theme.lavender : Theme.ivory)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(row.kept ? "Kept" : "Open")
    }
}

/// A thin horizon with the sun sitting on it; the sun lifts and the line
/// warms as promises are kept. Static between updates.
private struct HorizonLine: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let lineY = h * 0.75
            let r: CGFloat = 4.5
            let x = w * CGFloat(SunMath.anchorX)
            let y = lineY + r * CGFloat(0.84 - 2.04 * SunMath.clamp(fraction))
            ZStack {
                Rectangle()
                    .fill(LinearGradient(
                        colors: [Theme.lavender.opacity(0.25), Theme.apricot.opacity(0.35 + 0.55 * fraction), Theme.lavender.opacity(0.25)],
                        startPoint: .leading, endPoint: .trailing
                    ))
                    .frame(width: w, height: 1)
                    .position(x: w / 2, y: lineY)
                Circle()
                    .fill(Theme.apricot)
                    .frame(width: r * 2, height: r * 2)
                    .position(x: x, y: y)
                    .mask(Rectangle().frame(width: w, height: lineY).position(x: w / 2, y: lineY / 2))
            }
        }
        .accessibilityHidden(true)
    }
}
