import SwiftUI

// MARK: - Buttons

/// The one main action on a screen: pearl fill, obsidian text, 12pt corners.
struct PearlButtonStyle: ButtonStyle {
    var height: CGFloat = 50

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(OnePercentTheme.obsidian)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background {
                RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous)
                    .fill(OnePercentTheme.pearlFill)
            }
            .opacity(isEnabled ? 1 : 0.35)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(configuration.isPressed ? OnePercentMotion.press : OnePercentMotion.release,
                       value: configuration.isPressed)
    }

    @Environment(\.isEnabled) private var isEnabled
}

/// Secondary actions: smoked glass with a soft light along the bottom edge (Opal).
struct GlowButtonStyle: ButtonStyle {
    var height: CGFloat = 50

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(OnePercentTheme.pearl)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background { GlowEdge(fill: configuration.isPressed ? 1 : 0) }
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(configuration.isPressed ? OnePercentMotion.press : OnePercentMotion.release,
                       value: configuration.isPressed)
    }

    @Environment(\.isEnabled) private var isEnabled
}

extension ButtonStyle where Self == PearlButtonStyle {
    static var pearl: PearlButtonStyle { PearlButtonStyle() }
}

extension ButtonStyle where Self == GlowButtonStyle {
    static var glow: GlowButtonStyle { GlowButtonStyle() }
}

/// The glow-edged surface. `fill` (0...1) floods the edge light upward,
/// used by hold-to-confirm.
struct GlowEdge: View {
    var fill: Double = 0

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous)
        ZStack {
            shape.fill(Color(hex: 0x141417))
            shape
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.30 + 0.25 * fill), Color.white.opacity(0)],
                        startPoint: .bottom,
                        endPoint: UnitPoint(x: 0.5, y: 0.15 - 0.6 * fill)
                    )
                )
                .opacity(0.55 + 0.45 * fill)
            shape.strokeBorder(Color.white.opacity(0.08 + 0.2 * fill), lineWidth: 1)
        }
        .shadow(color: .white.opacity(0.10 + 0.18 * fill), radius: 10, y: 4)
    }
}

/// Hold to confirm: the edge light rises while the finger stays down, with a
/// rising haptic, and the action fires at the top.
struct HoldButton: View {
    let title: String
    var duration: Double = 0.8
    let action: () -> Void

    @State private var fill: Double = 0
    @State private var isHolding = false

    var body: some View {
        Text(title)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(OnePercentTheme.pearl)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background { GlowEdge(fill: fill) }
            .scaleEffect(isHolding ? 0.98 : 1)
            .contentShape(Rectangle())
            .onLongPressGesture(minimumDuration: duration, maximumDistance: 40) {
                HapticsEngine.shared.stopHoldRamp()
                HapticsEngine.shared.checkIn()
                isHolding = false
                fill = 0
                action()
            } onPressingChanged: { pressing in
                isHolding = pressing
                if pressing {
                    HapticsEngine.shared.startHoldRamp(duration: duration)
                    withAnimation(.timingCurve(0.3, 0, 0.6, 1, duration: duration)) { fill = 1 }
                } else {
                    HapticsEngine.shared.stopHoldRamp()
                    withAnimation(OnePercentMotion.release) { fill = 0 }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}

/// Buttons sink slightly under the finger and spring back.
struct PressableStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .animation(configuration.isPressed ? OnePercentMotion.press : OnePercentMotion.release,
                       value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableStyle {
    static var pressable: PressableStyle { PressableStyle() }
}

// MARK: - Chips, labels, tiles

/// Small rounded chip. Selected chips fill pearl with obsidian text.
struct TagChip: View {
    let title: String
    var symbol: String?
    var isOn = false

    var body: some View {
        HStack(spacing: 5) {
            if let symbol {
                Image(systemName: symbol).font(.system(size: 10, weight: .semibold))
            }
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
        }
        .foregroundStyle(isOn ? OnePercentTheme.obsidian : OnePercentTheme.pearl)
        .padding(.horizontal, 9)
        .frame(height: 26)
        .background {
            RoundedRectangle(cornerRadius: OnePercentTheme.Radius.chip, style: .continuous)
                .fill(isOn ? AnyShapeStyle(OnePercentTheme.pearlFill) : AnyShapeStyle(OnePercentTheme.glassFill))
        }
        .overlay {
            RoundedRectangle(cornerRadius: OnePercentTheme.Radius.chip, style: .continuous)
                .strokeBorder(isOn ? Color.clear : OnePercentTheme.hairline, lineWidth: 1)
        }
        .animation(OnePercentMotion.checkIn, value: isOn)
    }
}

/// Toggle chip, e.g. "2 min" for 2m Mode.
struct GlassToggleChip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            TagChip(title: title, isOn: isOn)
                .frame(minHeight: OnePercentTheme.tapHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Streak chip with a native `flame.fill` and a rolling count.
struct StreakPill: View {
    let count: Int

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .font(.system(size: 10, weight: .semibold))
            Text("\(count)")
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(count)))
        }
        .foregroundStyle(OnePercentTheme.pearl)
        .padding(.horizontal, 9)
        .frame(height: 26)
        .background {
            RoundedRectangle(cornerRadius: OnePercentTheme.Radius.chip, style: .continuous)
                .fill(OnePercentTheme.glassFill)
        }
        .overlay {
            RoundedRectangle(cornerRadius: OnePercentTheme.Radius.chip, style: .continuous)
                .strokeBorder(OnePercentTheme.hairline, lineWidth: 1)
        }
        .animation(OnePercentMotion.checkIn, value: count)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(count) day streak")
    }
}

/// "MORNING · 3" with a hairline running to the edge.
struct SectionLabel: View {
    let title: String
    var count: Int?
    var symbol: String?

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 5) {
                if let symbol {
                    Image(systemName: symbol).font(.system(size: 9, weight: .semibold))
                }
                Text(count.map { "\(title) · \($0)" } ?? title)
            }
            .eyebrowStyle()
            Rectangle()
                .fill(OnePercentTheme.divider)
                .frame(height: 1)
        }
        .accessibilityAddTraits(.isHeader)
    }
}

/// Rounded-square tile behind an SF Symbol. `filled` turns it pearl.
struct IconTile: View {
    let symbol: String
    var size: CGFloat = 30
    var filled = false

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(filled ? OnePercentTheme.obsidian : OnePercentTheme.pearl)
            .frame(width: size, height: size)
            .background {
                RoundedRectangle(cornerRadius: OnePercentTheme.Radius.tile, style: .continuous)
                    .fill(filled ? AnyShapeStyle(OnePercentTheme.pearlFill) : AnyShapeStyle(OnePercentTheme.glassFill))
            }
            .overlay {
                RoundedRectangle(cornerRadius: OnePercentTheme.Radius.tile, style: .continuous)
                    .strokeBorder(filled ? Color.clear : OnePercentTheme.hairline, lineWidth: 1)
            }
    }
}

/// Kept for older call sites (sandbox): the same tile at the old size.
struct IconBadge: View {
    let symbol: String
    var size: CGFloat = 36

    var body: some View {
        IconTile(symbol: symbol, size: size)
    }
}

/// Thin pearl progress line on a smoked track.
struct PearlProgressBar: View {
    let progress: Double
    var color: Color = OnePercentTheme.pearl

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.09))
                Capsule()
                    .fill(color)
                    .frame(width: max(proxy.size.height, proxy.size.width * min(max(progress, 0), 1)))
                    .opacity(progress > 0 ? 1 : 0)
            }
        }
        .animation(OnePercentMotion.checkIn, value: progress)
        .accessibilityHidden(true)
    }
}

/// Round smoked-glass control used by the Focus Timer (pause, play).
struct GlassOrbButton: View {
    let title: String
    var emphasized = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(emphasized ? OnePercentTheme.obsidian : OnePercentTheme.pearl)
                .frame(width: 64, height: 64)
                .background {
                    Circle().fill(emphasized ? AnyShapeStyle(OnePercentTheme.pearlFill) : AnyShapeStyle(Color(hex: 0x17171B)))
                }
                .overlay {
                    Circle().strokeBorder(Color.white.opacity(emphasized ? 0 : 0.12), lineWidth: 1)
                }
        }
        .buttonStyle(PressableStyle(pressedScale: 0.92))
    }
}

/// Three-column strip of numbers, separated by hairlines.
struct StatStrip: View {
    let items: [(value: String, label: String)]
    var valueSize: CGFloat = 24

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.value)
                        .font(.opNumber(valueSize))
                        .monospacedDigit()
                        .foregroundStyle(OnePercentTheme.pearl)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(item.label)
                        .font(.system(size: 11))
                        .foregroundStyle(OnePercentTheme.silver)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .overlay(alignment: .leading) {
                    if index > 0 {
                        Rectangle().fill(OnePercentTheme.divider).frame(width: 1)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .obsidianCard()
    }
}
