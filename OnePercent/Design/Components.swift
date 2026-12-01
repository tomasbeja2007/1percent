import SwiftUI

// MARK: Surfaces

/// A card is a lighter surface with a faint 1 pt edge, so it never sinks
/// into the black. No shadows, no gradients.
struct CardSurface: ViewModifier {
    @Environment(\.palette) private var palette
    @Environment(\.colorSchemeContrast) private var contrast
    var fill: Color = Theme.card
    var padding: CGFloat = Theme.cardPadding
    var edge: Bool = true

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
        return content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                shape
                    .fill(fill)
                    .overlay {
                        if edge || contrast == .increased {
                            shape.strokeBorder(palette.edge, lineWidth: 1)
                        }
                    }
            }
    }
}

extension View {
    func card(fill: Color = Theme.card, padding: CGFloat = Theme.cardPadding, edge: Bool = true) -> some View {
        modifier(CardSurface(fill: fill, padding: padding, edge: edge))
    }

    /// Standard screen background.
    func screenBackground() -> some View {
        background(Theme.canvas.ignoresSafeArea())
    }

    /// Sheets sit one step lighter than the canvas, like the tab bar.
    func sheetBackground() -> some View {
        background(Theme.elevated.ignoresSafeArea())
            .toolbarBackground(Theme.elevated, for: .navigationBar)
    }
}

// MARK: Buttons

/// Large pill. Primary actions are apricot; everything else is a dark raised
/// button. No cream or white fills. Presses to 0.98 over ~70 ms, releases
/// over ~110 ms, and only acts on release inside the target.
struct PillButtonStyle: ButtonStyle {
    /// `.ivory` is kept as a name for "primary" and renders apricot.
    enum Kind { case ivory, apricot, quiet }
    var kind: Kind = .ivory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .oneType(.bodyEmphasis)
            .multilineTextAlignment(.center)
            .foregroundStyle(foreground)
            .padding(.horizontal, 24)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Capsule().fill(background))
            .overlay {
                if kind == .quiet { Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 1) }
            }
            .opacity(isEnabled ? (pressed ? 0.88 : 1) : 0.45)
            .scaleEffect(pressed && !reduceMotion ? 0.98 : 1)
            .animation(pressed ? .easeOut(duration: 0.07) : .easeOut(duration: 0.11), value: pressed)
            .contentShape(Capsule())
    }

    private var foreground: Color {
        switch kind {
        case .ivory, .apricot: return Theme.onApricot
        case .quiet: return Theme.ivory
        }
    }

    private var background: Color {
        switch kind {
        case .ivory, .apricot: return Theme.apricot
        case .quiet: return Theme.raised
        }
    }
}

/// Small text and icon controls: a brief opacity change and a slight scale
/// on press. No colour flash.
struct TintButtonStyle: ButtonStyle {
    var color: Color = Theme.lavender
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(color)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(.easeOut(duration: configuration.isPressed ? 0.07 : 0.11), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

/// A 44 × 44 icon button with a meaningful accessibility label.
struct IconButton: View {
    let systemName: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .regular))
                .frame(width: Theme.minTarget, height: Theme.minTarget)
        }
        .buttonStyle(TintButtonStyle())
        .accessibilityLabel(label)
    }
}

// MARK: Check mark

struct CheckShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.08, y: rect.minY + rect.height * 0.54))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.38, y: rect.minY + rect.height * 0.82))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.92, y: rect.minY + rect.height * 0.2))
        return path
    }
}

// MARK: Section header

struct SectionLabel: View {
    let text: String
    @Environment(\.palette) private var palette

    var body: some View {
        Text(text)
            .oneType(.labelEmphasis)
            .foregroundStyle(palette.secondaryText)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: Formatting

enum Formats {
    static func longDate(_ day: DayKey) -> String {
        day.noonDate().formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    static func mediumDate(_ day: DayKey) -> String {
        day.noonDate().formatted(.dateTime.month(.wide).day().year())
    }

    static func shortDate(_ day: DayKey) -> String {
        day.noonDate().formatted(.dateTime.month(.abbreviated).day())
    }

    static func monthTitle(_ day: DayKey) -> String {
        day.noonDate().formatted(.dateTime.month(.wide).year())
    }

    static func time(_ reminder: ReminderTime) -> String {
        let date = Calendar.current.date(from: DateComponents(hour: reminder.hour, minute: reminder.minute)) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    static func schedule(_ schedule: Schedule) -> String {
        if schedule.isDaily { return "Every day" }
        if schedule.isWeekdaysOnly { return "Weekdays" }
        if schedule.isWeekendsOnly { return "Weekends" }
        if schedule.isEmpty { return "No days chosen" }
        let symbols = Calendar.current.shortWeekdaySymbols
        return orderedWeekdays().filter { schedule.weekdays.contains($0) }.map { symbols[$0 - 1] }.joined(separator: ", ")
    }

    /// Weekday numbers (1 = Sunday) in the user's locale order.
    static func orderedWeekdays() -> [Int] {
        let first = Calendar.current.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }
}
