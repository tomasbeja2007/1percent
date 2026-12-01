import SwiftUI

/// Compact glass toggle chip, e.g. "2m Mode". Off: smoked glass with pearl text.
/// On: illuminated pearl-silver with obsidian text.
struct GlassToggleChip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(isOn ? OnePercentTheme.obsidian : OnePercentTheme.pearl)
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background {
                    ZStack {
                        Capsule().fill(OnePercentTheme.glassFill)
                        Capsule()
                            .fill(OnePercentTheme.pearlFill)
                            .opacity(isOn ? 1 : 0)
                        Capsule()
                            .strokeBorder(isOn ? Color.white.opacity(0.55) : OnePercentTheme.hairline, lineWidth: 1)
                    }
                }
                .shadow(color: .white.opacity(isOn ? 0.22 : 0), radius: 10)
                .animation(OnePercentMotion.checkIn, value: isOn)
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Streak pill with a native `flame.fill` and a rolling, tabular count.
struct StreakPill: View {
    let count: Int

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "flame.fill")
                .font(.system(size: 14, weight: .semibold))
            Text("\(count)")
                .font(.system(size: 17, weight: .semibold))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(count)))
        }
        .foregroundStyle(OnePercentTheme.pearl)
        .padding(.horizontal, 14)
        .frame(height: 40)
        .obsidianGlass(Capsule())
        .animation(OnePercentMotion.checkIn, value: count)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(count) day streak")
    }
}

/// Small glass medallion behind a habit's SF Symbol in list rows.
struct IconBadge: View {
    let symbol: String
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.38, weight: .semibold))
            .foregroundStyle(OnePercentTheme.pearl)
            .frame(width: size, height: size)
            .background {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [OnePercentTheme.orbCoreEdge, OnePercentTheme.orbCoreDeep],
                            center: UnitPoint(x: 0.35, y: 0.3),
                            startRadius: 0,
                            endRadius: size * 0.7
                        )
                    )
            }
            .overlay {
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.32), .white.opacity(0.06), .white.opacity(0.18)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
    }
}

/// Round smoked-glass button used by the Focus Timer (Pause, 2m Done).
struct GlassOrbButton: View {
    let title: String
    var emphasized = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(OnePercentTheme.pearl)
                .frame(width: 84, height: 84)
                .background {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color(hex: 0x1C1C21), OnePercentTheme.orbCoreDeep],
                                center: UnitPoint(x: 0.4, y: 0.32),
                                startRadius: 0,
                                endRadius: 60
                            )
                        )
                }
                .overlay {
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(emphasized ? 0.75 : 0.28), .white.opacity(0.06),
                                         .white.opacity(emphasized ? 0.45 : 0.16)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: emphasized ? 1.6 : 1
                        )
                }
                .shadow(color: .white.opacity(emphasized ? 0.16 : 0), radius: 12)
        }
        .buttonStyle(PressableStyle(pressedScale: 0.93))
    }
}
