import SwiftUI

/// One compact habit row: icon tile, the habit, a short meta line, an optional
/// trailing note and a square check.
///
/// - Check: 0.88 → 1.06 → 1.0 on the check-in spring, fills pearl with a crisp
///   dark checkmark; the row softens to 78% opacity.
/// - 2m Mode: the title cross-morphs to the 2-minute fallback, staggered 35ms per row.
struct HabitCheckRow: View {
    let symbol: String
    let title: String
    let fallback: String
    let detail: String
    var trailing: String?
    let isDone: Bool
    let lowEnergy: Bool
    /// Position in the list, for the 2m Mode stagger.
    let index: Int
    var showsDivider = true
    let onToggle: () -> Void
    var onOpen: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: symbol, size: 30)

            VStack(alignment: .leading, spacing: 1) {
                ZStack(alignment: .leading) {
                    if lowEnergy {
                        Text(fallback).transition(.morph)
                    } else {
                        Text(title).transition(.morph)
                    }
                }
                .font(.opRowTitle)
                .foregroundStyle(isDone ? OnePercentTheme.silver : OnePercentTheme.pearl)
                .lineLimit(1)

                Text(detail)
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.silver.opacity(0.75))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { onOpen?() }

            if let trailing {
                Text(trailing)
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.silver)
            }

            Button(action: onToggle) {
                CheckCircle(isOn: isDone)
                    .frame(width: OnePercentTheme.tapHeight, height: OnePercentTheme.tapHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, -10)
            .accessibilityLabel(isDone ? "Completed" : "Mark complete")
        }
        .frame(minHeight: 50)
        .opacity(isDone ? 0.78 : 1)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Rectangle()
                    .fill(OnePercentTheme.divider)
                    .frame(height: 1)
                    .padding(.leading, 42)
            }
        }
        .animation(OnePercentMotion.staggered(index), value: lowEnergy)
        .animation(OnePercentMotion.checkIn, value: isDone)
        .accessibilityElement(children: .contain)
    }
}

/// Pearl square check with the check-in keyframe bounce.
struct CheckCircle: View {
    let isOn: Bool
    var diameter: CGFloat = 22

    private struct Bounce {
        var scale: CGFloat = 1
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: diameter * 0.3, style: .continuous)

        ZStack {
            shape
                .strokeBorder(Color.white.opacity(isOn ? 0 : 0.26), lineWidth: 1.3)

            shape
                .fill(OnePercentTheme.pearlFill)
                .shadow(color: .white.opacity(0.22), radius: 5)
                .scaleEffect(isOn ? 1 : 0.55)
                .opacity(isOn ? 1 : 0)

            Image(systemName: "checkmark")
                .font(.system(size: diameter * 0.48, weight: .bold))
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
