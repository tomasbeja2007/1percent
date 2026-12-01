import SwiftUI
import UIKit
import UserNotifications

/// Grouped near-black settings with aligned icons, visible values and native
/// switches for settings. Chevrons only where a row navigates.
struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase

    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var confirmErase = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle(isOn: Binding(get: { store.ledger.settings.remindersEnabled }, set: setReminders)) {
                        SettingsLabel(title: "Reminders", systemImage: "bell")
                    }
                    .tint(Theme.apricot)
                    LabeledContent {
                        Text(reminderSummary).foregroundStyle(palette.secondaryText)
                    } label: {
                        SettingsLabel(title: "Scheduled", systemImage: "clock")
                    }
                    if notificationStatus == .denied, let url = URL(string: UIApplication.openSettingsURLString) {
                        Link(destination: url) {
                            HStack {
                                SettingsLabel(title: "Allow notifications", systemImage: "arrow.up.forward.app")
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.secondaryText)
                            }
                        }
                    }
                } header: {
                    Text("Reminders")
                } footer: {
                    Text("Set a time on each promise in Promises. Reminders stay on this iPhone.")
                }
                .listRowBackground(Theme.surface)

                Section("Feedback") {
                    Toggle(isOn: Binding(get: { store.ledger.settings.haptics }, set: { store.setHaptics($0) })) {
                        SettingsLabel(title: "Haptics", systemImage: "hand.tap")
                    }
                    .tint(Theme.apricot)
                }
                .listRowBackground(Theme.surface)

                Section {
                    LabeledContent {
                        Text("On this iPhone").foregroundStyle(palette.secondaryText)
                    } label: {
                        SettingsLabel(title: "Your data", systemImage: "internaldrive")
                    }
                    Button(role: .destructive) { confirmErase = true } label: {
                        SettingsLabel(title: "Erase everything", systemImage: "trash", tint: Theme.danger)
                    }
                } header: {
                    Text("Data")
                } footer: {
                    Text("No account, no cloud, no tracking. A fresh start is there whenever you open the app.")
                }
                .listRowBackground(Theme.surface)

                Section {
                    LabeledContent {
                        Text(version).foregroundStyle(palette.secondaryText)
                    } label: {
                        SettingsLabel(title: "One Percent", systemImage: "sun.horizon")
                    }
                } footer: {
                    Text(Copy.tagline)
                }
                .listRowBackground(Theme.surface)

                #if DEBUG
                Section("Development") {
                    NavigationLink {
                        SunrisePoseGallery()
                    } label: {
                        SettingsLabel(title: "Sunrise poses", systemImage: "sunrise")
                    }
                    NavigationLink {
                        AwardRevealGallery()
                    } label: {
                        SettingsLabel(title: "Award reveal poses", systemImage: "square.stack.3d.up")
                    }
                }
                .listRowBackground(Theme.surface)
                #endif
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.canvas, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.tint(Theme.apricot)
                }
            }
            .confirmationDialog("Erase everything?", isPresented: $confirmErase, titleVisibility: .visible) {
                Button("Erase everything", role: .destructive) {
                    store.eraseEverything()
                    dismiss()
                }
            } message: {
                Text("Promises, history and achievements will be removed from this iPhone. This can't be undone.")
            }
        }
        .presentationBackground(Theme.canvas)
        .task { await refreshStatus() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refreshStatus() } }
        }
    }

    private var reminderSummary: String {
        let count = store.ledger.activePromises.filter { $0.reminder != nil }.count
        guard store.ledger.settings.remindersEnabled else { return "Off" }
        switch count {
        case 0: return "None set"
        case 1: return "1 promise"
        default: return "\(count) promises"
        }
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private func refreshStatus() async {
        notificationStatus = await ReminderScheduler.shared.authorizationStatus()
    }

    private func setReminders(_ on: Bool) {
        guard on else {
            store.setRemindersEnabled(false)
            return
        }
        Task { @MainActor in
            let granted = await ReminderScheduler.shared.requestAuthorization()
            await refreshStatus()
            store.setRemindersEnabled(granted)
        }
    }
}

private struct SettingsLabel: View {
    let title: String
    let systemImage: String
    var tint: Color = Theme.ivory
    @Environment(\.palette) private var palette

    var body: some View {
        Label {
            Text(title).oneType(.body).foregroundStyle(tint)
        } icon: {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(tint == Theme.ivory ? palette.secondaryText : tint)
                .frame(width: 24)
        }
        .frame(minHeight: Theme.minTarget)
    }
}
