import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case today, goals, year

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "Today"
        case .goals: "Goals"
        case .year: "Year"
        }
    }

    var symbol: String {
        switch self {
        case .today: "sun.max.fill"
        case .goals: "flag.fill"
        case .year: "circle.dotted"
        }
    }
}

/// Floating matte dark-glass dock pinned above the home indicator.
/// The active pill slides between tabs with `matchedGeometryEffect`.
struct FloatingTabDock: View {
    @Binding var selection: AppTab
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                button(for: tab)
            }
        }
        .padding(6)
        .background {
            ZStack {
                Capsule().fill(.ultraThinMaterial)
                Capsule().fill(OnePercentTheme.dockFill.opacity(0.78))
            }
            .environment(\.colorScheme, .dark)
        }
        .overlay {
            Capsule().strokeBorder(OnePercentTheme.hairline, lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.55), radius: 24, y: 12)
        .padding(.horizontal, 16)
        .padding(.bottom, 2)
    }

    private func button(for tab: AppTab) -> some View {
        let isActive = tab == selection

        return Button {
            guard !isActive else { return }
            HapticsEngine.shared.selection()
            withAnimation(OnePercentMotion.navigation) {
                selection = tab
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 19, weight: .semibold))
                    .symbolRenderingMode(.monochrome)
                    .frame(height: 22)
                Text(tab.title)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(isActive ? OnePercentTheme.pearl : OnePercentTheme.silver.opacity(0.62))
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background {
                if isActive {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 1))
                        .matchedGeometryEffect(id: "activePill", in: pill)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}
