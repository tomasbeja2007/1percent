import SwiftUI

// MARK: - Orb Lab (Goals tab in the sandbox)

/// Every orb size side by side, with live controls for progress, pearl and
/// ambient motion so the glass can be judged on device.
struct OrbLabView: View {
    let habits: [SandboxHabit]
    @Binding var progress: Double
    @Binding var pearl: Double
    @Binding var ambient: Bool

    private let goalWeights: [Double] = [1, 0.7, 0.45, 0.2]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                LabHeader(title: "Goals", subtitle: "Orb lab: press, drag and tilt any orb")

                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(habits.enumerated()), id: \.element.id) { index, habit in
                        let value = progress * goalWeights[index % goalWeights.count]
                        VStack(spacing: 8) {
                            ObsidianOrbView(.medallion, progress: value, pearl: pearl, ambient: ambient) {
                                Image(systemName: habit.symbol)
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundStyle(OnePercentTheme.pearl)
                                    .allowsHitTesting(false)
                            }
                            Text(habit.goal)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(OnePercentTheme.pearl)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text("\(Int((value * 100).rounded()))%")
                                .font(.system(size: 13))
                                .monospacedDigit()
                                .foregroundStyle(OnePercentTheme.silver)
                                .contentTransition(.numericText(value: value))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }

                ObsidianOrbView(.heroToday, progress: progress, pearl: pearl, ambient: ambient) {
                    VStack(spacing: 4) {
                        Text("Hero · 220pt").eyebrowStyle()
                        Text("\(Int((progress * 100).rounded()))%")
                            .font(.system(size: 50, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(OnePercentTheme.pearl)
                    }
                    .allowsHitTesting(false)
                }
                .frame(maxWidth: .infinity)

                HStack(spacing: 0) {
                    ForEach(0..<4, id: \.self) { index in
                        let ticks = 30
                        let lit = Int((progress * Double(ticks)).rounded())
                        VStack(spacing: 4) {
                            ObsidianOrbView(
                                .monthly(totalTicks: index == 0 ? ticks : 0, litTicks: lit),
                                light: index == 0 ? 1 : progress * 0.6,
                                pearl: index == 0 ? max(pearl, 1) : pearl * Double(3 - index) / 3,
                                interactive: true,
                                ambient: ambient
                            )
                            Text(index == 0 ? "\(lit)/\(ticks)" : "Monthly")
                                .font(.system(size: 13))
                                .monospacedDigit()
                                .foregroundStyle(index == 0 ? OnePercentTheme.pearl : OnePercentTheme.silver)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }

                VStack(alignment: .leading, spacing: 16) {
                    LabSlider(title: "Progress", value: $progress)
                    LabSlider(title: "Pearl", value: $pearl)
                    Toggle(isOn: $ambient) {
                        Text("Ambient breath + tilt")
                            .font(.opBody)
                            .foregroundStyle(OnePercentTheme.pearl)
                    }
                    .tint(OnePercentTheme.silver)
                }
                .padding(18)
                .obsidianCard()
            }
            .padding(.horizontal, OnePercentTheme.Spacing.screen)
            .padding(.top, 8)
            .padding(.bottom, OnePercentTheme.Spacing.dockClearance)
        }
        .scrollIndicators(.hidden)
    }
}

private struct LabSlider: View {
    let title: String
    @Binding var value: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.opBody)
                    .foregroundStyle(OnePercentTheme.pearl)
                Spacer()
                Text("\(Int((value * 100).rounded()))%")
                    .font(.opBody)
                    .monospacedDigit()
                    .foregroundStyle(OnePercentTheme.silver)
            }
            Slider(value: $value, in: 0...1)
                .tint(OnePercentTheme.pearl)
        }
    }
}

// MARK: - Year Lab (Year tab in the sandbox)

/// The 12 monthly orbs of the journey (dynamic, from the start month) and a
/// Haptics Lab that fires each Core Haptics pattern on its own.
struct YearLabView: View {
    let startDate: Date
    let wonToday: Bool

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    private var months: [Date] {
        let calendar = Calendar.current
        let start = calendar.dateInterval(of: .month, for: startDate)?.start ?? startDate
        return (0..<12).compactMap { calendar.date(byAdding: .month, value: $0, to: start) }
    }

    private var daysInCurrentMonth: Int {
        Calendar.current.range(of: .day, in: .month, for: startDate)?.count ?? 30
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                LabHeader(title: "Year", subtitle: "Your 12-month journey")

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(Array(months.enumerated()), id: \.offset) { index, month in
                        monthCell(index: index, month: month)
                    }
                }

                HapticsLabCard()
            }
            .padding(.horizontal, OnePercentTheme.Spacing.screen)
            .padding(.top, 8)
            .padding(.bottom, OnePercentTheme.Spacing.dockClearance)
        }
        .scrollIndicators(.hidden)
    }

    private func monthCell(index: Int, month: Date) -> some View {
        let isCurrent = index == 0
        let lit = wonToday ? 1 : 0

        return VStack(spacing: 2) {
            ObsidianOrbView(
                .monthly(totalTicks: isCurrent ? daysInCurrentMonth : 0, litTicks: lit),
                light: isCurrent ? 1 : 0,
                pearl: isCurrent ? 1 : 0
            )
            Text(month.formatted(.dateTime.month(.abbreviated)))
                .font(.system(size: 16, weight: isCurrent ? .semibold : .regular))
                .foregroundStyle(isCurrent ? OnePercentTheme.pearl : OnePercentTheme.silver.opacity(0.7))
            Text(isCurrent ? "\(lit)/\(daysInCurrentMonth)" : " ")
                .font(.system(size: 13))
                .monospacedDigit()
                .foregroundStyle(OnePercentTheme.pearl.opacity(0.85))
                .contentTransition(.numericText(value: Double(lit)))
                .animation(OnePercentMotion.checkIn, value: lit)
        }
    }
}

// MARK: - Haptics Lab

private struct HapticsLabCard: View {
    private struct Entry: Identifiable {
        let id: String
        let title: String
        let detail: String
        let pattern: HapticsEngine.Pattern
    }

    private let entries: [Entry] = [
        Entry(id: "check", title: "Habit check-in", detail: "Sharp tap + micro tick at 85ms", pattern: .checkIn),
        Entry(id: "pop", title: "Bubble Pop", detail: "Crisp pop at 90ms + resonant hum", pattern: .bubblePop),
        Entry(id: "low", title: "2m Mode", detail: "Soft double-tap, 75ms apart", pattern: .lowEnergyToggle),
        Entry(id: "day", title: "100% day", detail: "Two-beat cadence, 130ms apart", pattern: .dayComplete),
        Entry(id: "touch", title: "Orb touch", detail: "Soft contact when a finger lands", pattern: .orbTouch)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Haptics Lab").eyebrowStyle()
                .padding(.bottom, 6)

            ForEach(entries) { entry in
                Button {
                    HapticsEngine.shared.play(entry.pattern)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title)
                                .font(.opRowTitle)
                                .foregroundStyle(OnePercentTheme.pearl)
                            Text(entry.detail)
                                .font(.opCaption)
                                .foregroundStyle(OnePercentTheme.silver.opacity(0.8))
                        }
                        Spacer()
                        Image(systemName: "hand.tap")
                            .foregroundStyle(OnePercentTheme.silver)
                    }
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
            }

            Text("Signature texture: draw below")
                .font(.opRowTitle)
                .foregroundStyle(OnePercentTheme.pearl)
                .padding(.top, 10)
            SignaturePad()
        }
        .padding(18)
        .obsidianCard()
    }
}

/// Preview of the pact signature stroke: pearl 2.4pt line with a 4pt glow and
/// the throttled 45ms texture ticks while the finger moves.
private struct SignaturePad: View {
    @State private var strokes: [[CGPoint]] = []
    @State private var isDrawing = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            SignaturePath(strokes: strokes)
                .stroke(OnePercentTheme.pearl, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                .shadow(color: .white.opacity(0.55), radius: 4)
                .frame(maxWidth: .infinity)
                .frame(height: 140)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.white.opacity(0.03))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(OnePercentTheme.hairline, lineWidth: 1)
                )
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !isDrawing {
                                isDrawing = true
                                strokes.append([value.startLocation])
                            }
                            strokes[strokes.count - 1].append(value.location)
                            HapticsEngine.shared.signatureTick()
                        }
                        .onEnded { _ in
                            isDrawing = false
                        }
                )

            if !strokes.isEmpty {
                Button("Clear") {
                    withAnimation(OnePercentMotion.checkIn) { strokes.removeAll() }
                }
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(OnePercentTheme.silver)
                .padding(10)
                .transition(.opacity)
            }
        }
    }
}

/// Smooth strokes through the sampled points using quadratic curves between midpoints.
private struct SignaturePath: Shape {
    let strokes: [[CGPoint]]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for points in strokes {
            guard let first = points.first else { continue }
            path.move(to: first)
            if points.count == 1 {
                path.addLine(to: first)
                continue
            }
            for index in 1..<points.count {
                let previous = points[index - 1]
                let current = points[index]
                let mid = CGPoint(x: (previous.x + current.x) / 2, y: (previous.y + current.y) / 2)
                path.addQuadCurve(to: mid, control: previous)
            }
            if let last = points.last { path.addLine(to: last) }
        }
        return path
    }
}

// MARK: - Shared lab chrome

private struct LabHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.opLargeTitle)
                .foregroundStyle(OnePercentTheme.pearl)
            Text(subtitle)
                .font(.system(size: 17))
                .foregroundStyle(OnePercentTheme.silver)
        }
    }
}
