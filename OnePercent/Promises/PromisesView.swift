import SwiftUI

/// A quiet list of active commitments, with archived ones one step away.
struct PromisesView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.palette) private var palette

    @State private var editing: Promise?
    @State private var adding = false
    @State private var editMode: EditMode = .inactive
    @State private var showLimit = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.ledger.listedPromises) { promise in
                        Button { editing = promise } label: { PromiseRow(promise: promise) }
                            .buttonStyle(CardRowButtonStyle())
                            .listRowBackground(Theme.surface)
                            .listRowSeparatorTint(palette.separator)
                    }
                    .onMove { store.movePromises(fromOffsets: $0, toOffset: $1) }
                } header: {
                    header
                } footer: {
                    footer
                }

                if !store.ledger.archivedPromises.isEmpty {
                    Section {
                        NavigationLink {
                            ArchivedPromisesView()
                        } label: {
                            Label("Archived", systemImage: "archivebox")
                                .oneType(.body)
                                .foregroundStyle(Theme.ivory)
                                .badge(store.ledger.archivedPromises.count)
                        }
                        .listRowBackground(Theme.surface)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .screenBackground()
            .environment(\.editMode, $editMode)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $editing) { PromiseEditor(mode: .edit($0)) }
            .sheet(isPresented: $adding) { PromiseEditor(mode: .add) }
            .limitExplanation(isPresented: $showLimit, limit: store.activeLimit)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Promises")
                    .oneType(.screenTitle)
                    .foregroundStyle(Theme.ivory)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if store.ledger.listedPromises.count > 1 {
                    Button(editMode == .active ? "Done" : "Reorder") {
                        withAnimation { editMode = editMode == .active ? .inactive : .active }
                    }
                    .oneType(.labelEmphasis)
                    .buttonStyle(TintButtonStyle(color: Theme.apricot, pressedColor: Theme.ivory))
                    .frame(minHeight: Theme.minTarget)
                }
            }
            Button {
                if store.canAddPromise { adding = true } else { showLimit = true }
            } label: {
                Label("Add promise", systemImage: "plus")
            }
            .buttonStyle(PillButtonStyle(kind: store.canAddPromise ? .ivory : .quiet))
        }
        .textCase(nil)
        .padding(.horizontal, -4)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var footer: some View {
        if !store.canAddPromise {
            Text("\(Copy.limitExplanation(limit: store.activeLimit).title) \(Copy.limitExplanation(limit: store.activeLimit).message)")
                .oneType(.caption)
                .foregroundStyle(palette.secondaryText)
        } else if store.ledger.listedPromises.isEmpty {
            Text("Start with one small thing.")
                .oneType(.caption)
                .foregroundStyle(palette.secondaryText)
        }
    }
}

private struct PromiseRow: View {
    let promise: Promise
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(promise.full)
                    .oneType(.bodyEmphasis)
                    .foregroundStyle(Theme.ivory)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Tiny: \(promise.tiny)")
                    .oneType(.label)
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .oneType(.caption)
                    .foregroundStyle(promise.status == .paused ? Theme.apricot : palette.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.secondaryText)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the editor.")
    }

    private var detail: String {
        var parts: [String] = []
        if promise.status == .paused { parts.append("Paused") }
        parts.append(Formats.schedule(promise.schedule))
        if let reminder = promise.reminder { parts.append("Reminder \(Formats.time(reminder))") }
        return parts.joined(separator: " · ")
    }
}

struct ArchivedPromisesView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.palette) private var palette
    @State private var showLimit = false

    var body: some View {
        List {
            Section {
                ForEach(store.ledger.archivedPromises) { promise in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(promise.full)
                                .oneType(.bodyEmphasis)
                                .foregroundStyle(Theme.ivory)
                            Text("Started \(Formats.mediumDate(promise.createdDay)) · \(keptCount(promise)) kept")
                                .oneType(.label, monospacedDigits: true)
                                .foregroundStyle(palette.secondaryText)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Button("Restore") {
                            if store.canAddPromise { store.setStatus(.active, for: promise.id) } else { showLimit = true }
                        }
                            .oneType(.labelEmphasis)
                            .buttonStyle(TintButtonStyle(color: Theme.apricot, pressedColor: Theme.ivory))
                            .frame(minWidth: Theme.minTarget, minHeight: Theme.minTarget)
                    }
                    .listRowBackground(Theme.surface)
                }
            } footer: {
                Text("Archived promises keep their history. Their kept days still count in Progress.")
                    .oneType(.caption)
                    .foregroundStyle(palette.secondaryText)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .screenBackground()
        .limitExplanation(isPresented: $showLimit, limit: store.activeLimit)
        .navigationTitle("Archived")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.canvas, for: .navigationBar)
    }

    private func keptCount(_ promise: Promise) -> Int {
        store.ledger.completions.filter { $0.promiseID == promise.id }.count
    }
}

/// Create or update a promise: identity, full and tiny actions, schedule,
/// optional reminder; pause or archive an existing one.
struct PromiseEditor: View {
    enum Mode {
        case add
        case edit(Promise)
    }

    let mode: Mode

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @State private var draft = PromiseDraft()
    @State private var loaded = false
    @State private var confirmArchive = false
    @State private var showLimit = false

    private var existing: Promise? {
        if case .edit(let promise) = mode { return store.ledger.promise(promise.id) }
        return nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if existing == nil {
                        Menu {
                            ForEach(IdentityPreset.all) { preset in
                                Button(preset.identity) { draft = PromiseDraft(preset: preset) }
                            }
                        } label: {
                            Label("Start from a suggestion", systemImage: "sparkle.magnifyingglass")
                                .oneType(.labelEmphasis)
                                .foregroundStyle(Theme.apricot)
                                .frame(minHeight: Theme.minTarget)
                        }
                    }
                    LabeledField(label: "Who I want to become", placeholder: "Someone who…", text: $draft.identity)
                    LabeledField(label: "Full promise", placeholder: "Read 10 pages", text: $draft.full,
                                 hint: "Specific enough that you know when it's done.")
                    LabeledField(label: "Tiny version", placeholder: "Read one page", text: $draft.tiny,
                                 hint: "The same promise, small enough for a difficult day.")
                    ScheduleField(schedule: $draft.schedule)
                    ReminderField(remind: $draft.remind, time: $draft.reminderTime)

                    if let promise = existing {
                        VStack(spacing: 10) {
                            if promise.status == .paused {
                                Button("Resume") {
                                    if store.canAddPromise { setStatus(.active) } else { showLimit = true }
                                }
                                    .buttonStyle(PillButtonStyle(kind: .quiet))
                            } else {
                                Button("Pause") { setStatus(.paused) }
                                    .buttonStyle(PillButtonStyle(kind: .quiet))
                            }
                            Button("Archive") { confirmArchive = true }
                                .oneType(.body)
                                .buttonStyle(TintButtonStyle(color: Theme.danger, pressedColor: Theme.ivory))
                                .frame(maxWidth: .infinity, minHeight: Theme.minTarget)
                            Text("Changes apply from today. Earlier days keep what they were.")
                                .oneType(.caption)
                                .foregroundStyle(palette.secondaryText)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                        }
                        .padding(.top, 8)
                    }
                }
                .padding(Theme.sideMargin)
            }
            .scrollDismissesKeyboard(.interactively)
            .screenBackground()
            .navigationTitle(existing == nil ? "New promise" : "Edit promise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.canvas, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.tint(Theme.lavender)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .tint(Theme.apricot)
                        .disabled(!draft.isValid)
                }
            }
            .confirmationDialog("Archive this promise?", isPresented: $confirmArchive, titleVisibility: .visible) {
                Button("Archive", role: .destructive) { setStatus(.archived) }
            } message: {
                Text("It leaves Today. Its history stays in Progress, and you can restore it later.")
            }
        }
        .presentationBackground(Theme.canvas)
        .limitExplanation(isPresented: $showLimit, limit: store.activeLimit)
        .interactiveDismissDisabled(isDirty)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let existing { draft = PromiseDraft(promise: existing) }
        }
    }

    private var isDirty: Bool {
        if let existing { return draft != PromiseDraft(promise: existing) }
        return draft != PromiseDraft()
    }

    private func save() {
        let identity = cleanedIdentity
        let saved: Bool
        if let existing {
            saved = store.updatePromise(existing.id, identity: identity, full: draft.full, tiny: draft.tiny,
                                        schedule: draft.schedule, reminder: draft.reminder)
        } else {
            saved = store.addPromise(identity: identity, full: draft.full, tiny: draft.tiny,
                                     schedule: draft.schedule, reminder: draft.reminder)
        }
        if saved {
            if draft.reminder != nil, !store.ledger.settings.remindersEnabled { store.setRemindersEnabled(true) }
            dismiss()
        }
    }

    private var cleanedIdentity: String {
        let value = draft.identity.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.lowercased() == "someone who" ? "" : value
    }

    private func setStatus(_ status: PromiseStatus) {
        guard let existing else { return }
        if isDirty, draft.isValid { save() }
        if store.setStatus(status, for: existing.id) { dismiss() }
    }
}

extension View {
    /// The calm note shown when someone tries to go past the active limit.
    /// A design choice, not an error: no upgrade, no warning colour.
    func limitExplanation(isPresented: Binding<Bool>, limit: Int) -> some View {
        let copy = Copy.limitExplanation(limit: limit)
        return alert(copy.title, isPresented: isPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(limit < Ledger.maxActiveExtended
                 ? "\(copy.message) If you need more room, Settings can allow up to five."
                 : copy.message)
        }
    }
}
