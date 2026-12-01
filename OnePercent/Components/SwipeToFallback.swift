import SwiftUI

/// Swipe a Today row left to reveal a pearl "2m" button that logs the
/// habit's 2-minute version. Horizontal drags only, so the list still scrolls.
struct SwipeToFallback<Content: View>: View {
    let isEnabled: Bool
    let action: () -> Void
    @ViewBuilder let content: Content

    @State private var offset: CGFloat = 0
    @State private var isOpen = false
    @State private var isHorizontal: Bool?

    private let reveal: CGFloat = 66

    var body: some View {
        ZStack(alignment: .trailing) {
            Button {
                close()
                action()
            } label: {
                Text("2m")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(OnePercentTheme.obsidian)
                    .frame(width: 54, height: 34)
                    .background(RoundedRectangle(cornerRadius: OnePercentTheme.Radius.control, style: .continuous)
                        .fill(OnePercentTheme.pearlFill))
            }
            .buttonStyle(.pressable)
            .opacity(Double(min(1, -offset / reveal)))
            .scaleEffect(0.8 + 0.2 * min(1, -offset / reveal))
            .accessibilityLabel("Log the 2-minute version")
            .accessibilityHidden(!isOpen)

            content
                .offset(x: offset)
        }
        .contentShape(Rectangle())
        .simultaneousGesture(dragGesture, including: isEnabled ? .all : .subviews)
        .onChange(of: isEnabled) { _, enabled in
            if !enabled { close() }
        }
        .accessibilityAction(named: "Log 2-minute version") {
            if isEnabled { action() }
        }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                if isHorizontal == nil {
                    isHorizontal = abs(value.translation.width) > abs(value.translation.height)
                }
                guard isHorizontal == true else { return }
                let base = isOpen ? -reveal : 0
                let proposed = base + value.translation.width
                // Rubber-band past the reveal width.
                offset = proposed < -reveal ? -reveal + (proposed + reveal) * 0.3 : min(0, proposed)
            }
            .onEnded { value in
                defer { isHorizontal = nil }
                guard isHorizontal == true else { return }
                let base = isOpen ? -reveal : 0
                let shouldOpen = base + value.predictedEndTranslation.width < -reveal / 2
                if shouldOpen && !isOpen { HapticsEngine.shared.selection() }
                withAnimation(OnePercentMotion.checkIn) {
                    isOpen = shouldOpen
                    offset = shouldOpen ? -reveal : 0
                }
            }
    }

    private func close() {
        withAnimation(OnePercentMotion.checkIn) {
            isOpen = false
            offset = 0
        }
    }
}
