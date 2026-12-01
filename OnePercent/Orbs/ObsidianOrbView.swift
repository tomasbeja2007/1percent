import SwiftUI

/// The one live glass orb in 1%: the Today bubble, the Focus Timer bubble,
/// goal and milestone medallions, and the monthly orbs are all this view.
///
/// It is drawn entirely in code (SwiftUI layers + the `obsidianGlass` Metal
/// shader) so it breathes on the 5.6 s ambient period, follows device tilt,
/// gathers light under a finger, and animates progress at the display's full
/// refresh rate. The PNG orbs in `Shared/WidgetOrbs.xcassets` are only for
/// WidgetKit, where live shaders are not allowed, and as the lighting reference.
///
/// Layers, bottom to top:
/// 1. deep radial obsidian core (#050507 → #16161B), lit by the Metal shader
/// 2. specular rim sweep drifting on `TimelineView(.animation)`
/// 3. crisp top-left crescent highlight (white 42% → 0%)
/// 4. bottom-right rim bounce (#E4E4E7 @ 25%)
/// 5. progress arc, or the radial tick ring for monthly orbs
struct ObsidianOrbView<Content: View>: View {
    enum Kind: Equatable {
        /// Today hero bubble, 220pt.
        case heroToday
        /// Focus Timer bubble, 240pt, with the outer silver countdown arc.
        case focusTimer
        /// Goal / milestone medallion, 62pt.
        case medallion
        /// Monthly orb, 54pt, with a radial tick ring (`totalTicks` 0 hides it).
        case monthly(totalTicks: Int, litTicks: Int)

        var diameter: CGFloat {
            switch self {
            case .heroToday: 220
            case .focusTimer: 240
            case .medallion: 62
            case .monthly: 54
            }
        }

        /// The square the view occupies in layout, including rings.
        var footprint: CGFloat {
            switch self {
            case .focusTimer: diameter * Self.countdownRingScale
            case .monthly: diameter + 22
            default: diameter
            }
        }

        static var countdownRingScale: CGFloat { 1.4 }

        fileprivate var breathes: Bool {
            self == .heroToday || self == .focusTimer
        }

        fileprivate var defaultInteractive: Bool {
            switch self {
            case .monthly: false
            default: true
            }
        }

        fileprivate var arc: OrbSurface.Arc {
            switch self {
            case .heroToday: .init(insetRatio: 0.018, width: 2.2)
            case .medallion: .init(insetRatio: 0.075, width: 2)
            case .focusTimer, .monthly: .hidden
            }
        }
    }

    let kind: Kind
    /// 0...1. Drives the progress arc (or countdown arc for the Focus Timer).
    var progress: Double
    /// 0...1. Rim brightness and internal refraction; defaults to `progress`.
    var light: Double
    /// 0...1. Cross-fades the body from obsidian to lit pearl-silver.
    var pearl: Double
    var interactive: Bool
    var ambient: Bool
    let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var press: Double = 0
    @State private var touch = CGPoint(x: -0.35, y: -0.35)
    @State private var isTouching = false

    init(
        _ kind: Kind,
        progress: Double = 0,
        light: Double? = nil,
        pearl: Double = 0,
        interactive: Bool? = nil,
        ambient: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.kind = kind
        self.progress = min(max(progress, 0), 1)
        self.light = min(max(light ?? progress, 0), 1)
        self.pearl = min(max(pearl, 0), 1)
        self.interactive = interactive ?? kind.defaultInteractive
        self.ambient = ambient
        self.content = content()
    }

    private var isAnimating: Bool { ambient && !reduceMotion }

    var body: some View {
        let d = kind.diameter

        ZStack {
            decorations

            ZStack {
                TimelineView(.animation(paused: !isAnimating)) { context in
                    OrbSurface(
                        diameter: d,
                        phase: isAnimating ? OnePercentMotion.ambientPhase(at: context.date) : 0.9,
                        tilt: isAnimating ? OrbTiltSource.shared.current : .zero,
                        breathes: kind.breathes && isAnimating,
                        arc: kind.arc,
                        progress: progress,
                        light: light,
                        pearl: pearl,
                        press: press,
                        touch: touch
                    )
                }
                .frame(width: d, height: d)

                content
            }
            .frame(width: d, height: d)
            .scaleEffect(1 - 0.035 * press)
            .contentShape(Circle())
            .simultaneousGesture(touchGesture(diameter: d), including: interactive ? .all : .subviews)
        }
        .frame(width: kind.footprint, height: kind.footprint)
        .task(id: isAnimating) {
            guard isAnimating else { return }
            OrbTiltSource.shared.subscribe()
            defer { OrbTiltSource.shared.unsubscribe() }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3600))
            }
        }
    }

    // MARK: Rings outside the glass

    @ViewBuilder
    private var decorations: some View {
        switch kind {
        case .focusTimer:
            CountdownRing(progress: progress)
                .frame(width: kind.footprint - 6, height: kind.footprint - 6)

        case let .monthly(totalTicks, litTicks) where totalTicks > 0:
            TickRing(total: totalTicks, lit: litTicks, radius: kind.diameter / 2 + 7)

        default:
            EmptyView()
        }
    }

    // MARK: Finger contact

    private func touchGesture(diameter d: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                let point = CGPoint(
                    x: min(max(value.location.x / d * 2 - 1, -1), 1),
                    y: min(max(value.location.y / d * 2 - 1, -1), 1)
                )
                if !isTouching {
                    isTouching = true
                    HapticsEngine.shared.orbTouch()
                    withAnimation(OnePercentMotion.press) {
                        press = 1
                        touch = point
                    }
                } else {
                    withAnimation(.interactiveSpring(response: 0.18, dampingFraction: 0.86)) {
                        touch = point
                    }
                }
            }
            .onEnded { _ in
                isTouching = false
                withAnimation(OnePercentMotion.release) {
                    press = 0
                }
            }
    }
}

extension ObsidianOrbView where Content == EmptyView {
    init(
        _ kind: Kind,
        progress: Double = 0,
        light: Double? = nil,
        pearl: Double = 0,
        interactive: Bool? = nil,
        ambient: Bool = true
    ) {
        self.init(kind, progress: progress, light: light, pearl: pearl,
                  interactive: interactive, ambient: ambient) { EmptyView() }
    }
}

// MARK: - Glass surface

/// The per-frame glass. Animatable so progress, light, pearl and finger
/// contact interpolate smoothly into every layer, including the shader.
private struct OrbSurface: View, Animatable {
    struct Arc {
        var insetRatio: CGFloat
        var width: CGFloat
        static let hidden = Arc(insetRatio: -1, width: 0)
        var isVisible: Bool { insetRatio >= 0 }
    }

    let diameter: CGFloat
    let phase: Double
    let tilt: SIMD2<Double>
    let breathes: Bool
    let arc: Arc

    var progress: Double
    var light: Double
    var pearl: Double
    var press: Double
    var touch: CGPoint

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>,
                                       AnimatablePair<Double, AnimatablePair<Double, CGPoint.AnimatableData>>> {
        get {
            AnimatablePair(AnimatablePair(progress, light),
                           AnimatablePair(pearl, AnimatablePair(press, touch.animatableData)))
        }
        set {
            progress = newValue.first.first
            light = newValue.first.second
            pearl = newValue.second.first
            press = newValue.second.second.first
            touch.animatableData = newValue.second.second.second
        }
    }

    var body: some View {
        let d = diameter
        let breath = breathes ? 1 + 0.006 * sin(phase) : 1
        let rimLight = 0.32 + 0.68 * light
        let sweepAngle = 45 + 16 * sin(phase) - 32 * tilt.x + 20 * tilt.y
        let shift = CGSize(width: -tilt.x * d * 0.014, height: tilt.y * d * 0.014)

        ZStack {
            // Halo: the pearl-silver glow when the day is won.
            Circle()
                .stroke(Color.white.opacity(0.26 * light), lineWidth: max(1.5, d * 0.012))
                .blur(radius: d * 0.05)

            // 1. Core, lit by the Metal shader.
            core(d)

            // 2. Specular rim sweep + base hairline rim.
            Circle()
                .strokeBorder(Color.white.opacity(0.14 + 0.26 * light), lineWidth: max(0.75, d * 0.004))
            Circle()
                .strokeBorder(
                    AngularGradient(
                        stops: [
                            .init(color: .white.opacity(0), location: 0),
                            .init(color: .white.opacity(0), location: 0.34),
                            .init(color: .white.opacity(0.9), location: 0.5),
                            .init(color: .white.opacity(0), location: 0.66),
                            .init(color: .white.opacity(0), location: 1)
                        ],
                        center: .center,
                        angle: .degrees(sweepAngle)
                    ),
                    lineWidth: max(1, d * 0.011)
                )
                .opacity(rimLight)

            // 3. Crisp top-left crescent highlight.
            Crescent()
                .fill(
                    LinearGradient(
                        colors: [.white.opacity(0.42), .white.opacity(0)],
                        startPoint: .topLeading,
                        endPoint: UnitPoint(x: 0.55, y: 0.6)
                    )
                )
                .padding(d * 0.035)
                .offset(shift)
                .blur(radius: max(0.3, d * 0.002))

            // 4. Bottom-right rim bounce.
            Circle()
                .strokeBorder(
                    AngularGradient(
                        stops: [
                            .init(color: OnePercentTheme.rimBounce.opacity(0), location: 0.36),
                            .init(color: OnePercentTheme.rimBounce.opacity(0.25 + 0.20 * light), location: 0.5),
                            .init(color: OnePercentTheme.rimBounce.opacity(0), location: 0.64)
                        ],
                        center: .center,
                        angle: .degrees(-135 - 18 * tilt.x)
                    ),
                    lineWidth: d * 0.028
                )
                .blur(radius: d * 0.011)
                .offset(x: -shift.width * 0.5, y: -shift.height * 0.5)

            // 5. Progress arc.
            if arc.isVisible {
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(OnePercentTheme.pearl, style: StrokeStyle(lineWidth: arc.width, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(d * arc.insetRatio + arc.width / 2)
                    .shadow(color: .white.opacity(0.45), radius: 3)
                    .opacity(progress > 0.001 ? 1 : 0)
            }
        }
        .frame(width: d, height: d)
        .scaleEffect(breath)
    }

    private func core(_ d: CGFloat) -> some View {
        let shader = ShaderLibrary.obsidianGlass(
            .float2(d, d),
            .float(phase),
            .float2(tilt.x, tilt.y),
            .float2(touch.x, touch.y),
            .float(press),
            .float(light)
        )

        return ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: OnePercentTheme.orbCoreDeep, location: 0),
                            .init(color: OnePercentTheme.orbCoreDeep, location: 0.72),
                            .init(color: OnePercentTheme.orbCoreEdge, location: 1)
                        ],
                        center: UnitPoint(x: 0.47, y: 0.5),
                        startRadius: 0,
                        endRadius: d / 2
                    )
                )
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: 0xF2F2F4), Color(hex: 0xBDBDC2), Color(hex: 0x6B6B72)],
                        center: UnitPoint(x: 0.34, y: 0.3),
                        startRadius: 0,
                        endRadius: d * 0.62
                    )
                )
                .opacity(pearl)
        }
        .compositingGroup()
        .colorEffect(shader)
    }
}

/// Outer arc of the top-left highlight: the orb minus a slightly larger disc
/// shifted down-right.
private struct Crescent: Shape {
    func path(in rect: CGRect) -> Path {
        let outer = Path(ellipseIn: rect)
        let inner = Path(ellipseIn: rect
            .insetBy(dx: -rect.width * 0.015, dy: -rect.height * 0.015)
            .offsetBy(dx: rect.width * 0.06, dy: rect.height * 0.085))
        return outer.subtracting(inner)
    }
}

// MARK: - Rings

/// Focus Timer: luminous silver arc of the remaining time over a faint track.
private struct CountdownRing: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.07), lineWidth: 2)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        colors: [OnePercentTheme.silver.opacity(0.55), OnePercentTheme.pearl],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360 * max(progress, 0.001))
                    ),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: .white.opacity(0.55), radius: 5)
                .shadow(color: .white.opacity(0.22), radius: 16)
        }
    }
}

/// Monthly orb: one hairline tick per day, lit as days are won.
private struct TickRing: View {
    let total: Int
    let lit: Int
    let radius: CGFloat

    var body: some View {
        ZStack {
            ForEach(0..<total, id: \.self) { index in
                Capsule()
                    .fill(index < lit ? OnePercentTheme.pearl : Color.white.opacity(0.13))
                    .frame(width: 1.5, height: 5)
                    .offset(y: -radius)
                    .rotationEffect(.degrees(Double(index) / Double(total) * 360))
            }
        }
        .animation(OnePercentMotion.checkIn, value: lit)
    }
}
