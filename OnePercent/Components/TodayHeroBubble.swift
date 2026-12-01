import SwiftUI

/// The Today hero: a 220pt live obsidian bubble showing "1% DAILY · Day N" and
/// the live vote status, cross-morphing to "2-Min Safety Net" in 2m Mode.
/// `celebrateTrigger` plays the gentle 1.03× breath when the day is won.
struct TodayHeroBubble: View {
    let dayNumber: Int
    let lowEnergy: Bool
    let votes: Int
    let total: Int
    let celebrateTrigger: Int

    private var progress: Double { total == 0 ? 0 : Double(votes) / Double(total) }

    private var statusLine: String {
        if total == 0 { return "Add a goal to begin" }
        if votes == 0 { return "Cast your first vote" }
        if votes >= total { return "1% won today" }
        return "\(votes) of \(total) votes cast"
    }

    var body: some View {
        ObsidianOrbView(.heroToday, progress: progress, light: progress) {
            VStack(spacing: 6) {
                ZStack {
                    if lowEnergy {
                        Text("Low-Energy Day").eyebrowStyle().transition(.morph)
                    } else {
                        Text("1% Daily").eyebrowStyle().transition(.morph)
                    }
                }

                ZStack {
                    if lowEnergy {
                        Text("2-Min Safety Net")
                            .font(.system(size: 30, weight: .semibold))
                            .transition(.morph)
                    } else {
                        Text("Day \(dayNumber)")
                            .font(.system(size: 54, weight: .semibold))
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(dayNumber)))
                            .transition(.morph)
                    }
                }
                .foregroundStyle(OnePercentTheme.pearl)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

                ZStack {
                    if lowEnergy {
                        Text("Keep the identity alive").transition(.morph)
                    } else {
                        Text(statusLine)
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(votes)))
                            .transition(.morph)
                    }
                }
                .font(.system(size: 17))
                .foregroundStyle(OnePercentTheme.pearl.opacity(0.78))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 26)
            .animation(OnePercentMotion.checkIn, value: lowEnergy)
            .animation(OnePercentMotion.checkIn, value: votes)
            .allowsHitTesting(false)
        }
        .modifier(DayCompleteBreath(trigger: celebrateTrigger))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lowEnergy ? "Low-energy day, 2-minute safety net" : "Day \(dayNumber), \(statusLine)")
    }
}

/// The gentle 1.03× breath when the day reaches 100%.
struct DayCompleteBreath: ViewModifier {
    let trigger: Int

    struct Values {
        var scale: CGFloat = 1
    }

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: Values(), trigger: trigger) { view, value in
            view.scaleEffect(value.scale)
        } keyframes: { _ in
            KeyframeTrack(\.scale) {
                SpringKeyframe(1.03, duration: 0.42, spring: OnePercentMotion.breathSpring)
                SpringKeyframe(1.0, duration: 0.9, spring: OnePercentMotion.breathSpring)
            }
        }
    }
}
