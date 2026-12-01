import SwiftUI
import UIKit
import UserNotifications
import UniformTypeIdentifiers

/// Grouped near-black settings with aligned icons, visible values and native
/// switches for settings. Chevrons only where a row navigates.
struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase

    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var confirmErase = false
    @State private var exportURL: URL?
    @State private var importing = false
    @State private var pendingImport: Ledger?
    @State private var importFailed = false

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

                Section {
                    Toggle(isOn: Binding(get: { store.ledger.settings.allowFiveActive }, set: { store.setAllowFiveActive($0) })) {
                        SettingsLabel(title: "Allow up to five active promises", systemImage: "square.stack")
                    }
                    .tint(Theme.apricot)
                } header: {
                    Text("Promises")
                } footer: {
                    Text("Three keeps the day clear. Five is there if you need it.")
                }
                .listRowBackground(Theme.surface)

                Section("Feedback") {
                    Toggle(isOn: Binding(get: { store.ledger.settings.haptics }, set: { store.setHaptics($0) })) {
                        SettingsLabel(title: "Haptics", systemImage: "hand.tap")
                    }
                    .tint(Theme.apricot)
                    Toggle(isOn: Binding(get: { store.ledger.settings.liveActivity }, set: { store.setLiveActivity($0) })) {
                        SettingsLabel(title: "Today on the Lock Screen", systemImage: "sun.horizon")
                    }
                    .tint(Theme.apricot)
                }
                .listRowBackground(Theme.surface)

                Section {
                    Toggle(isOn: Binding(get: { store.ledger.settings.iCloudSync }, set: { store.setICloudSync($0) })) {
                        SettingsLabel(title: "Sync with iCloud", systemImage: "icloud")
                    }
                    .tint(Theme.apricot)
                    if store.ledger.settings.iCloudSync && !CloudSync.isAccountAvailable {
                        Text("This iPhone isn't signed in to iCloud. Everything stays here until it is.")
                            .oneType(.caption)
                            .foregroundStyle(palette.secondaryText)
                    }
                } header: {
                    Text("iCloud")
                } footer: {
                    Text("Off by default. Uses your own iCloud account, no sign-up. Promises, kept days and achievements stay in step across your devices. The app works the same offline.")
                }
                .listRowBackground(Theme.surface)

                Section {
                    if let exportURL {
                        ShareLink(item: exportURL) {
                            SettingsLabel(title: "Export backup", systemImage: "square.and.arrow.up")
                        }
                    }
                    Button { importing = true } label: {
                        SettingsLabel(title: "Import backup", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Text("Backup")
                } footer: {
                    Text("A single file you can keep anywhere. Importing adds what's in it; for any day recorded in both, the newest wins.")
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
                Text("Promises, history and achievements will be removed from this iPhone. Turn off iCloud sync on your other devices first if you want them gone there too. This can't be undone.")
            }
        }
        .presentationBackground(Theme.canvas)
        .task { await refreshStatus() }
        .task(id: store.ledger) { writeExport() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            readImport(result)
        }
        .confirmationDialog("Import this backup?", isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } }), titleVisibility: .visible) {
            Button("Import") {
                if let ledger = pendingImport { store.mergeIn(ledger) }
                pendingImport = nil
            }
        } message: {
            Text("Promises and kept days from the file are added. For a day recorded in both places, the newest record wins.")
        }
        .alert("That file couldn't be read", isPresented: $importFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Choose a One Percent backup file.")
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refreshStatus() } }
        }
    }

    private func writeExport() {
        guard let data = store.backupData() else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(Backup.fileName(on: store.today))
        do {
            try data.write(to: url, options: [.atomic])
            exportURL = url
        } catch {
            exportURL = nil
        }
    }

    private func readImport(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        if let data = try? Data(contentsOf: url), let ledger = try? Backup.ledger(from: data) {
            pendingImport = ledger
        } else {
            importFailed = true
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
