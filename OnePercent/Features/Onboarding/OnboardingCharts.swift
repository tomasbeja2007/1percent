import SwiftUI

// MARK: - Plotting

/// Maps unit values (x 0...1 left to right, y 0...1 bottom to top) into a rect.
struct ChartSpace {
    let rect: CGRect

    func point(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: rect.minX + rect.width * x, y: rect.maxY - rect.height * y)
    }
}

/// A curve y = f(x) over part of the unit range. Sampled once at creation and
/// stored as plain unit points, so the shape stays a simple Sendable value.
struct CurveShape: Shape {
    let points: [CGPoint]

    init(f: (Double) -> Double, from: Double = 0, to: Double = 1, samples: Int = 90) {
        points = (0...samples).map { index in
            let x = from + (to - from) * Double(index) / Double(samples)
            return CGPoint(x: x, y: f(x))
        }
    }

    func path(in rect: CGRect) -> Path {
        let space = ChartSpace(rect: rect)
        var path = Path()
        for (index, point) in points.enumerated() {
            let mapped = space.point(point.x, point.y)
            if index == 0 { path.move(to: mapped) } else { path.addLine(to: mapped) }
        }
        return path
    }
}

/// The area between two curves over a range (used for the valley).
struct BandShape: Shape {
    let upperPoints: [CGPoint]
    let lowerPoints: [CGPoint]

    init(upper: (Double) -> Double, lower: (Double) -> Double, from: Double = 0, to: Double = 1, samples: Int = 60) {
        let xs = (0...samples).map { from + (to - from) * Double($0) / Double(samples) }
        upperPoints = xs.map { CGPoint(x: $0, y: upper($0)) }
        lowerPoints = xs.map { CGPoint(x: $0, y: lower($0)) }
    }

    func path(in rect: CGRect) -> Path {
        let space = ChartSpace(rect: rect)
        var path = Path()
        for (index, point) in upperPoints.enumerated() {
            let mapped = space.point(point.x, point.y)
            if index == 0 { path.move(to: mapped) } else { path.addLine(to: mapped) }
        }
        for point in lowerPoints.reversed() {
            path.addLine(to: space.point(point.x, point.y))
        }
        path.closeSubpath()
        return path
    }
}

/// A chart card: plot area with axis labels underneath, drawn in on appear.
private struct ChartCard<Plot: View>: View {
    let xLabels: [(x: Double, text: String)]
    var height: CGFloat = 250
    @ViewBuilder let plot: (_ drawn: CGFloat, _ space: ChartSpace) -> Plot

    @State private var drawn: CGFloat = 0

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { proxy in
                let space = ChartSpace(rect: CGRect(origin: .zero, size: proxy.size))
                ZStack(alignment: .topLeading) {
                    // Faint horizontal guides.
                    ForEach(1..<4, id: \.self) { line in
                        Path { path in
                            let y = proxy.size.height * CGFloat(line) / 4
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: proxy.size.width, y: y))
                        }
                        .stroke(Color.white.opacity(0.05), lineWidth: 1)
                    }
                    plot(drawn, space)
                }
            }
            .frame(height: height)

            GeometryReader { proxy in
                ForEach(Array(xLabels.enumerated()), id: \.offset) { _, label in
                    Text(label.text)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(OnePercentTheme.dim)
                        .fixedSize()
                        .position(x: min(max(proxy.size.width * label.x, 22), proxy.size.width - 22), y: 6)
                }
            }
            .frame(height: 12)
        }
        .padding(14)
        .obsidianCard()
        .onAppear {
            withAnimation(OnePercentMotion.draw.delay(0.2)) { drawn = 1 }
        }
    }
}

private struct ChartLabel: View {
    let text: String
    var bright = false

    var body: some View {
        Text(text)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(bright ? OnePercentTheme.pearl : OnePercentTheme.silver)
            .multilineTextAlignment(.center)
            .fixedSize()
    }
}

// MARK: - 06 The 3-week cliff

struct CliffChartScreen: View {
    let onContinue: () -> Void

    /// Big bursts: a willpower spike that collapses by week 3.
    static func burst(_ x: Double) -> Double {
        0.07 + 0.82 * exp(-pow((x - 0.13) / 0.07, 2))
    }

    /// 1% daily: slow, then compounding.
    static func steady(_ x: Double) -> Double {
        0.07 + 0.76 * pow(x, 1.55)
    }

    var body: some View {
        OnboardingScaffold(
            eyebrow: "The science",
            title: "Why most big goals fade in 3 weeks.",
            subtitle: "Willpower fades fast. Tiny daily systems don’t."
        ) {
            ChartCard(xLabels: [(0, "Day 1"), (0.3, "Week 3"), (0.65, "Month 6"), (1, "1 year")]) { drawn, space in
                ZStack(alignment: .topLeading) {
                    CurveShape(f: Self.steady)
                        .trim(from: 0, to: drawn)
                        .stroke(OnePercentTheme.pearl, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                        .shadow(color: .white.opacity(0.4), radius: 6)
                    CurveShape(f: Self.burst, to: 0.72)
                        .trim(from: 0, to: drawn)
                        .stroke(OnePercentTheme.silver.opacity(0.7),
                                style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [4, 4]))
                    ChartLabel(text: "Big bursts")
                        .position(space.point(0.13, 0.97))
                    ChartLabel(text: "1% daily", bright: true)
                        .position(space.point(0.88, Self.steady(0.88) + 0.11))
                        .opacity(Double(drawn))
                }
            }

            HStack(alignment: .top, spacing: 10) {
                IconTile(symbol: "bolt.slash", size: 28)
                Text("Motivation spikes, then drops. A small daily step keeps going when it does.")
                    .font(.system(size: 13))
                    .foregroundStyle(OnePercentTheme.silver)
            }
        } footer: {
            Button("Continue", action: onContinue)
                .buttonStyle(.pearl)
        }
    }
}

// MARK: - 07 Plateau of latent potential

struct PlateauChartScreen: View {
    let onContinue: () -> Void

    static func expected(_ x: Double) -> Double { 0.06 + 0.78 * x }
    static func actual(_ x: Double) -> Double { 0.06 + pow(x, 3) }
    /// Where results overtake expectations: x^2 = 0.78.
    static let breakthrough = pow(0.78, 0.5)

    var body: some View {
        OnboardingScaffold(
            eyebrow: "Atomic Habits",
            title: "Why most people quit right before it works.",
            subtitle: "Results lag behind your effort, until they suddenly don’t."
        ) {
            ChartCard(xLabels: [(0, "Start"), (0.5, "Time"), (1, "Now")]) { drawn, space in
                let b = Self.breakthrough
                ZStack(alignment: .topLeading) {
                    BandShape(upper: Self.expected, lower: Self.actual, from: 0.02, to: b)
                        .fill(Color.white.opacity(0.09))
                        .opacity(Double(drawn))
                    CurveShape(f: Self.expected)
                        .trim(from: 0, to: drawn)
                        .stroke(OnePercentTheme.silver.opacity(0.7),
                                style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [4, 4]))
                    CurveShape(f: Self.actual)
                        .trim(from: 0, to: drawn)
                        .stroke(OnePercentTheme.pearl, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                        .shadow(color: .white.opacity(0.4), radius: 6)

                    Group {
                        Circle()
                            .fill(OnePercentTheme.pearl)
                            .frame(width: 9, height: 9)
                            .shadow(color: .white.opacity(0.8), radius: 6)
                            .position(space.point(b, Self.actual(b)))
                        ChartLabel(text: "Breakthrough", bright: true)
                            .position(space.point(b - 0.2, Self.actual(b) + 0.06))
                    }
                    .opacity(Double(drawn))
                }
            }

            // The wedge between the lines is too thin for text at phone width,
            // so the three lines are named in a legend underneath.
            HStack(spacing: 14) {
                legend(dashed: true, "What you expect")
                legend(dashed: false, "What actually happens")
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(Color.white.opacity(0.14))
                        .frame(width: 14, height: 9)
                    Text("Valley of disappointment")
                }
            }
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(OnePercentTheme.silver)
            .lineLimit(1)
            .minimumScaleFactor(0.75)

            Text("1% tracks every vote you cast, so you never quit in the valley.")
                .font(.system(size: 13))
                .foregroundStyle(OnePercentTheme.silver)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
        } footer: {
            Button("Continue", action: onContinue)
                .buttonStyle(.pearl)
        }
    }
}

private func legend(dashed: Bool, _ title: String) -> some View {
    HStack(spacing: 5) {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 4))
            path.addLine(to: CGPoint(x: 16, y: 4))
        }
        .stroke(dashed ? OnePercentTheme.silver.opacity(0.7) : OnePercentTheme.pearl,
                style: StrokeStyle(lineWidth: dashed ? 1.5 : 2.2, lineCap: .round, dash: dashed ? [3, 3] : []))
        .frame(width: 16, height: 8)
        Text(title)
    }
}

// MARK: - 15 12-month trajectory

struct TrajectoryScreen: View {
    @Bindable var state: OnboardingState
    let onContinue: () -> Void

    static func path(_ x: Double) -> Double { 0.06 + 0.84 * pow(x, 2) }
    static let baseline = 0.1

    private var goalsText: String {
        state.drafts.count == 1 ? "your goal" : "all \(state.drafts.count) goals"
    }

    private var lede: String {
        switch state.historyChoice {
        case "4–5 years", "Too many to count":
            "This time the system does the remembering. At 1% a day, you reach \(goalsText) ahead of schedule."
        default:
            "At 1% a day, you reach \(goalsText) ahead of schedule."
        }
    }

    var body: some View {
        let markers: [(x: Double, title: String)] = [
            (0.28, "Day 30 · habit locked"),
            (0.6, "Day 100 · identity shift"),
            (1.0, "Month 10 · \(goalsText)")
        ]

        OnboardingScaffold(
            eyebrow: "Your forecast",
            title: "\(state.firstName), here are your next 12 months.",
            subtitle: lede
        ) {
            ChartCard(xLabels: [(0, "Day 1"), (0.28, "Day 30"), (0.6, "Day 100"), (1, "Month 10")]) { drawn, space in
                ZStack(alignment: .topLeading) {
                    CurveShape(f: { _ in Self.baseline })
                        .stroke(OnePercentTheme.silver.opacity(0.5),
                                style: StrokeStyle(lineWidth: 1.2, dash: [3, 4]))
                    ChartLabel(text: "Without a system")
                        .position(space.point(0.82, Self.baseline + 0.07))
                    CurveShape(f: Self.path)
                        .trim(from: 0, to: drawn)
                        .stroke(OnePercentTheme.pearl, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                        .shadow(color: .white.opacity(0.4), radius: 6)
                    ForEach(Array(markers.enumerated()), id: \.offset) { _, marker in
                        Circle()
                            .fill(OnePercentTheme.pearl)
                            .frame(width: 8, height: 8)
                            .shadow(color: .white.opacity(0.8), radius: 5)
                            .position(space.point(marker.x, Self.path(marker.x)))
                        ChartLabel(text: marker.title.replacingOccurrences(of: " · ", with: "\n"),
                                   bright: marker.x == 1)
                            .position(space.point(min(marker.x, 0.86) - 0.04, Self.path(marker.x) + 0.13))
                    }
                    .opacity(Double(drawn))
                }
            }
        } footer: {
            Button("Make it official", action: onContinue)
                .buttonStyle(.pearl)
        }
    }
}
