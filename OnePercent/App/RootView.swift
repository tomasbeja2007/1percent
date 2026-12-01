import SwiftUI
import UIKit
import Combine

enum AppTab: String, CaseIterable, Identifiable {
    case today, progress, promises

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "Today"
        case .progress: return "Progress"
        case .promises: return "Promises"
        }
    }

    var icon: String {
        switch self {
        case .today: return "sun.horizon"
        case .progress: return "calendar"
        case .promises: return "list.bullet"
        }
    }
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tab: AppTab = .today

    var body: some View {
        ZStack {
            if store.ledger.onboarded {
                main.transition(.opacity)
            } else {
                OnboardingFlow().transition(.opacity)
            }
            if let milestone = store.milestone {
                MilestoneView(days: max(milestone, store.ledger.practiceDays.count)) { store.closeMilestone() }
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: store.ledger.onboarded)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: store.milestone)
        .onAppear {
            store.refreshDay()
            Haptics.prepare()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.refreshDay() }
            if phase == .background { store.sceneWentToBackground() }
        }
        .onOpenURL { url in
            // onepercent://today from widgets and the Live Activity.
            if url.scheme == "onepercent" {
                store.refreshDay()
                tab = .today
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in store.refreshDay() }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in store.refreshDay() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in store.refreshDay() }
        .alert("Couldn't save", isPresented: saveFailurePresented, presenting: store.saveFailure) { failure in
            Button("Try again") { failure.retry() }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Nothing was changed. Your last saved state is still here.")
        }
    }

    /// All three destinations stay alive so each keeps its scroll position.
    private var main: some View {
        ZStack {
            TodayView(tab: $tab).tabContent(tab == .today)
            ProgressScreen(tab: $tab, isActive: tab == .progress).tabContent(tab == .progress)
            PromisesView().tabContent(tab == .promises)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OneTabBar(selection: $tab)
        }
    }

    private var saveFailurePresented: Binding<Bool> {
        Binding(get: { store.saveFailure != nil }, set: { if !$0 { store.saveFailure = nil } })
    }
}

private extension View {
    func tabContent(_ isSelected: Bool) -> some View {
        opacity(isSelected ? 1 : 0)
            .allowsHitTesting(isSelected)
            .accessibilityHidden(!isSelected)
    }
}

/// Three labelled destinations on a low, dark bar with a quiet top edge.
/// Selection: an apricot stroke under the icon and brighter text.
struct OneTabBar: View {
    @Binding var selection: AppTab
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = tab == selection
                Button { selection = tab } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? Theme.apricot : palette.secondaryText)
                            .frame(height: 22)
                        Capsule()
                            .fill(Theme.apricot)
                            .frame(width: 22, height: 3)
                            .opacity(isSelected ? 1 : 0)
                        Text(tab.title)
                            .oneType(.tab)
                            .foregroundStyle(isSelected ? Theme.apricot : palette.secondaryText)
                    }
                    .padding(.vertical, 4)
                    .padding(.horizontal, 14)
                    .background {
                        // A warm wash behind the selected destination, so it reads at a glance.
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Theme.apricot.opacity(isSelected ? 0.14 : 0))
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
            }
        }
        .animation(.easeOut(duration: 0.12), value: selection)
        .padding(.horizontal, 8)
        .padding(.top, 6)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .background {
            Theme.elevated
                .overlay(alignment: .top) {
                    Rectangle().fill(palette.edge).frame(height: 1)
                }
                .ignoresSafeArea(edges: .bottom)
        }
    }
}
