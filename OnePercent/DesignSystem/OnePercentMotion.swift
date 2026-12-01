import SwiftUI

/// The single source of motion in 1%. Nothing in the app uses linear or
/// ease-in-out curves or the default animation; every movement routes through here.
enum OnePercentMotion {
    // MARK: Springs

    /// Screen transitions, sheets, Goal Detail push and the tab dock pill.
    static let navigation = Animation.spring(response: 0.42, dampingFraction: 0.84)
    /// Habit check-in, 2m Mode morph, orb rim illumination, rescue pill dismissal.
    static let checkIn = Animation.spring(response: 0.28, dampingFraction: 0.76)
    /// Focus Timer 00:00 "Bubble Pop" snap and silver shockwave ring.
    static let bubblePop = Animation.spring(response: 0.34, dampingFraction: 0.62)
    /// Ambient specular highlight drift across the obsidian glass bubble.
    static let ambientBreathPeriod: TimeInterval = 5.6

    // The same springs as `Spring` values, for keyframe tracks.
    static let navigationSpring = Spring(response: 0.42, dampingRatio: 0.84)
    static let checkInSpring = Spring(response: 0.28, dampingRatio: 0.76)
    static let bubblePopSpring = Spring(response: 0.34, dampingRatio: 0.62)
    /// Critically damped spring for decays the spec defines by duration (shockwave, flash).
    static func settle(_ duration: TimeInterval) -> Spring { Spring(duration: duration, bounce: 0) }
    /// Slow, soft spring for the 100% day "breath".
    static let breathSpring = Spring(response: 0.62, dampingRatio: 0.88)

    /// Press-down on a live orb (finger contact) and its release.
    static let press = Animation.spring(response: 0.22, dampingFraction: 0.82)
    static let release = Animation.spring(response: 0.38, dampingFraction: 0.58)

    // MARK: Timings

    /// Delay between rows when the 2m Mode morph ripples down the list.
    static let rowStagger: TimeInterval = 0.035
    /// Bubble compresses to 0.96 over this window before the pop.
    static let popCompress: TimeInterval = 0.09
    /// Shockwave ring expands 1.0× → 1.55× while fading 0.85 → 0 over this window.
    static let shockwave: TimeInterval = 0.42
    /// Pause after the pop before the timer settles back to Today.
    static let popSettle: TimeInterval = 0.72

    static func staggered(_ index: Int) -> Animation {
        checkIn.delay(Double(index) * rowStagger)
    }

    /// Ambient phase in radians, periodic on `ambientBreathPeriod`.
    /// Kept small so it stays exact when handed to the GPU as a 32-bit float.
    static func ambientPhase(at date: Date) -> Double {
        let t = date.timeIntervalSinceReferenceDate
            .truncatingRemainder(dividingBy: ambientBreathPeriod)
        return t / ambientBreathPeriod * 2 * .pi
    }
}

// MARK: - Transitions

/// Text cross-morph used for 2m Mode and bubble subtitles: soft blur + fade + 6pt lift.
private struct MorphModifier: ViewModifier {
    let amount: Double
    let lift: CGFloat

    func body(content: Content) -> some View {
        content
            .opacity(1 - amount)
            .blur(radius: 6 * amount)
            .offset(y: lift * amount)
    }
}

extension AnyTransition {
    static var morph: AnyTransition {
        .asymmetric(
            insertion: .modifier(
                active: MorphModifier(amount: 1, lift: 6),
                identity: MorphModifier(amount: 0, lift: 6)
            ),
            removal: .modifier(
                active: MorphModifier(amount: 1, lift: -6),
                identity: MorphModifier(amount: 0, lift: -6)
            )
        )
    }
}

// MARK: - Press feedback

/// Buttons sink to 96% under the finger and spring back on release.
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
