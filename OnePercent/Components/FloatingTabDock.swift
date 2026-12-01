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

/// Compact floating dark-glass dock above the home indicator. The active
/// highlight slides between tabs with `matchedGeometryEffect`.
struct FloatingTabDock: View {
    @Binding var selection: AppTab
    @Namespace private var highlight

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                button(for: tab)
            }
        }
        .padding(4)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 18, style: .continuous).fill(OnePercentTheme.dockFill.opacity(0.82))
            }
            .environment(\.colorScheme, .dark)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(OnePercentTheme.hairline, lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.6), radius: 20, y: 10)
        .padding(.horizontal, 22)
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
            VStack(spacing: 2) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .symbolRenderingMode(.monochrome)
                    .frame(height: 19)
                Text(tab.title)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(isActive ? OnePercentTheme.pearl : OnePercentTheme.silver.opacity(0.55))
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background {
                if isActive {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                        .matchedGeometryEffect(id: "activeTab", in: highlight)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}
