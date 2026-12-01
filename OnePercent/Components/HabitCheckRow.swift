import SwiftUI

/// One row of the "Today's 1%" card.
///
/// - Check circle: 0.88 → 1.06 → 1.0 on the check-in spring, fills pearl-white
///   with a crisp dark checkmark; the row softens to 78% opacity.
/// - 2m Mode: the title cross-morphs to the 2-minute fallback, staggered 35ms per row.
struct HabitCheckRow: View {
    let symbol: String
    let title: String
    let fallback: String
    let detail: String
    let isDone: Bool
    let lowEnergy: Bool
    /// Position in the list, for the 2m Mode stagger.
    let index: Int
    var showsDivider = true
    let onToggle: () -> Void
    var onOpen: (() -> Void)?

    var body: some View {
        HStack(spacing: 14) {
            IconBadge(symbol: symbol)

            VStack(alignment: .leading, spacing: 3) {
                ZStack(alignment: .leading) {
                    if lowEnergy {
                        Text(fallback).transition(.morph)
                    } else {
                        Text(title).transition(.morph)
                    }
                }
                .font(.opRowTitle)
                .foregroundStyle(OnePercentTheme.pearl)
                .lineLimit(1)

                if !lowEnergy {
                    Text(detail)
                        .font(.opCaption)
                        .foregroundStyle(OnePercentTheme.silver.opacity(0.8))
                        .lineLimit(1)
                        .transition(.morph)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { onOpen?() }

            Button(action: onToggle) {
                CheckCircle(isOn: isDone)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isDone ? "Completed" : "Mark complete")
        }
        .padding(.vertical, 10)
        .opacity(isDone ? 0.78 : 1)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Rectangle()
                    .fill(Color.white.opacity(0.07))
                    .frame(height: 1)
                    .padding(.leading, 58)
            }
        }
        .animation(OnePercentMotion.staggered(index), value: lowEnergy)
        .animation(OnePercentMotion.checkIn, value: isDone)
        .accessibilityElement(children: .contain)
    }
}

/// Pearl check circle with the check-in keyframe bounce.
struct CheckCircle: View {
    let isOn: Bool
    var diameter: CGFloat = 32

    private struct Bounce {
        var scale: CGFloat = 1
    }

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(Color.white.opacity(isOn ? 0 : 0.24), lineWidth: 1.2)

            Circle()
                .fill(OnePercentTheme.pearlFill)
                .overlay {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [.white.opacity(0.9), .white.opacity(0)],
                                center: UnitPoint(x: 0.3, y: 0.25),
                                startRadius: 0,
                                endRadius: diameter * 0.45
                            )
                        )
                }
                .overlay(Circle().strokeBorder(Color.white.opacity(0.7), lineWidth: 0.75))
                .shadow(color: .white.opacity(0.25), radius: 6)
                .scaleEffect(isOn ? 1 : 0.55)
                .opacity(isOn ? 1 : 0)

            Image(systemName: "checkmark")
                .font(.system(size: diameter * 0.4, weight: .bold))
                .foregroundStyle(OnePercentTheme.obsidian)
                .scaleEffect(isOn ? 1 : 0.4)
                .opacity(isOn ? 1 : 0)
        }
        .frame(width: diameter, height: diameter)
        .keyframeAnimator(initialValue: Bounce(), trigger: isOn) { content, value in
            content.scaleEffect(value.scale)
        } keyframes: { _ in
            KeyframeTrack(\.scale) {
                CubicKeyframe(0.88, duration: 0.07)
                SpringKeyframe(1.06, duration: 0.12, spring: OnePercentMotion.checkInSpring)
                SpringKeyframe(1.0, duration: 0.3, spring: OnePercentMotion.checkInSpring)
            }
        }
        .animation(OnePercentMotion.checkIn, value: isOn)
    }
}
