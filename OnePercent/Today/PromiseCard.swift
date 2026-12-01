import SwiftUI

/// One promise on Today. The habit name and the circular control form one
/// large target for the full promise; the tiny version sits below in plain
/// language. Once kept, the card stays put and shows what was actually done.
struct PromiseCard: View {
    let promise: Promise
    let completion: Completion?
    var focus: AccessibilityFocusState<UUID?>.Binding
    let onFull: () -> Void
    let onTiny: () -> Void
    let onUndo: () -> Void

    @Environment(\.palette) private var palette

    private var isDone: Bool { completion != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: { if !isDone { onFull() } }) {
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        let identity = Copy.firstPerson(promise.identity)
                        if !identity.isEmpty {
                            Text(identity)
                                .oneType(.label)
                                .foregroundStyle(palette.secondaryText)
                        }
                        Text(promise.full)
                            .oneType(.row)
                            .foregroundStyle(Theme.ivory)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    CompletionMark(done: isDone)
                }
                .frame(minHeight: Theme.minTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(CardRowButtonStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(promise.full)
            .accessibilityValue(isDone ? "Kept. \(completion?.actionText ?? "")" : "Not kept yet")
            .accessibilityHint(isDone ? "" : "Marks the full promise as kept.")
            .accessibilityAddTraits(isDone ? [.isSelected] : [])
            .accessibilityAction(named: "Undo") { if isDone { onUndo() } }
            .accessibilityFocused(focus, equals: promise.id)

            Rectangle()
                .fill(palette.separator)
                .frame(height: 1)
                .padding(.vertical, 12)

            if let completion {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.apricot)
                        .accessibilityHidden(true)
                    Text(completion.actionText)
                        .oneType(.body)
                        .foregroundStyle(Theme.ivory)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button("Undo", action: onUndo)
                        .oneType(.labelEmphasis)
                        .buttonStyle(TintButtonStyle())
                        .frame(minWidth: Theme.minTarget, minHeight: Theme.minTarget)
                        .accessibilityLabel("Undo \(completion.actionText)")
                }
                .frame(minHeight: Theme.minTarget)
                .accessibilityElement(children: .contain)
            } else {
                Button(action: onTiny) {
                    Text(Copy.tinyLink(promise.tiny))
                        .oneType(.body)
                        .frame(maxWidth: .infinity, minHeight: Theme.minTarget, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TintButtonStyle(color: palette.secondaryText))
                .accessibilityHint("Opens the tiny version to confirm.")
            }
        }
        .card()
    }
}

/// The circle at the right of each card: apricot fill and a drawn check.
struct CompletionMark: View {
    let done: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(palette.controlStroke, lineWidth: 2)
                .opacity(done ? 0 : 1)
            Circle()
                .fill(Theme.apricot)
                .shadow(color: Theme.apricot.opacity(done ? 0.45 : 0), radius: 8)
                .scaleEffect(done ? 1 : 0.55)
                .opacity(done ? 1 : 0)
            CheckShape()
                .trim(from: 0, to: done ? 1 : 0)
                .stroke(Theme.onApricot, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .padding(9)
        }
        .frame(width: 32, height: 32)
        .frame(width: Theme.minTarget, height: Theme.minTarget)
        // 150 ms reveal: fill lands first, the check finishes drawing at F9.
        .animation(reduceMotion ? nil : .timingCurve(0.25, 0.8, 0.3, 1, duration: SunMath.checkDuration), value: done)
        .accessibilityHidden(true)
    }
}

/// Rows press to 0.98 with a brief opacity change; release restores them.
struct CardRowButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(.easeOut(duration: configuration.isPressed ? 0.07 : 0.11), value: configuration.isPressed)
    }
}
