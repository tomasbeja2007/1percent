import SwiftUI

/// A quiet list of active commitments, with archived ones one step away.
struct PromisesView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var editing: Promise?
    @State private var adding = false
    @State private var reordering = false
    @State private var showLimit = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.cardSpacing) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Promises")
                            .oneType(.screenTitle)
                            .foregroundStyle(Theme.ivory)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        if store.ledger.listedPromises.count > 1 {
                            Button(reordering ? "Done" : "Reorder") {
                                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { reordering.toggle() }
                            }
                            .oneType(.labelEmphasis)
                            .buttonStyle(TintButtonStyle(color: Theme.apricot))
                            .frame(minHeight: Theme.minTarget)
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 4)

                    let listed = store.ledger.listedPromises
                    ForEach(Array(listed.enumerated()), id: \.element.id) { index, promise in
                        PromiseRow(
                            promise: promise,
                            reordering: reordering,
                            canMoveUp: index > 0,
                            canMoveDown: index < listed.count - 1,
                            open: { editing = promise },
                            moveUp: { move(from: index, to: index - 1) },
                            moveDown: { move(from: index, to: index + 2) }
                        )
                    }

                    Button {
                        if store.canAddPromise { adding = true } else { showLimit = true }
                    } label: {
                        Label("Add promise", systemImage: "plus")
                    }
                    .buttonStyle(PillButtonStyle(kind: listed.isEmpty ? .apricot : .quiet))
                    .padding(.top, 4)

                    if !store.canAddPromise {
                        Text("\(Copy.limitExplanation(limit: store.activeLimit).title) \(Copy.limitExplanation(limit: store.activeLimit).message)")
                            .oneType(.caption)
                            .foregroundStyle(palette.secondaryText)
                    } else if listed.isEmpty {
                        Text("Start with one small thing.")
                            .oneType(.caption)
                            .foregroundStyle(palette.secondaryText)
                    }

                    if !store.ledger.archivedPromises.isEmpty {
                        NavigationLink {
                            ArchivedPromisesView()
                        } label: {
                            HStack {
                                Label("Archived", systemImage: "archivebox")
                                    .oneType(.body)
                                    .foregroundStyle(Theme.ivory)
                                Spacer()
                                Text("\(store.ledger.archivedPromises.count)")
                                    .oneType(.label, monospacedDigits: true)
                                    .foregroundStyle(palette.secondaryText)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.secondaryText)
                            }
                            .frame(minHeight: Theme.minTarget)
                            .card(padding: 12)
                        }
                        .buttonStyle(CardRowButtonStyle())
                        .padding(.top, 8)
                    }
                }
                .sideMargins()
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .screenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $editing) { PromiseEditor(mode: .edit($0)) }
            .sheet(isPresented: $adding) { PromiseEditor(mode: .add) }
            .limitExplanation(isPresented: $showLimit, limit: store.activeLimit)
        }
    }

    private func move(from index: Int, to destination: Int) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            store.movePromises(fromOffsets: IndexSet(integer: index), toOffset: destination)
        }
    }
}

private struct PromiseRow: View {
    let promise: Promise
    let reordering: Bool
    let canMoveUp: Bool
    let canMoveDown: Bool
    let open: () -> Void
    let moveUp: () -> Void
    let moveDown: () -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 12) {
            Button(action: open) {
                HStack(spacing: 12) {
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
                        Text("Tiny: \(promise.tiny)")
                            .oneType(.label)
                            .foregroundStyle(palette.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(detail)
                            .oneType(.caption)
                            .foregroundStyle(promise.status == .paused ? Theme.apricot : palette.secondaryText)
                            .padding(.top, 2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !reordering {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.secondaryText)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(CardRowButtonStyle())
            .accessibilityElement(children: .combine)
            .accessibilityHint("Opens the editor.")

            if reordering {
                VStack(spacing: 0) {
                    IconButton(systemName: "chevron.up", label: "Move up", action: moveUp)
                        .disabled(!canMoveUp)
                        .opacity(canMoveUp ? 1 : 0.3)
                    IconButton(systemName: "chevron.down", label: "Move down", action: moveDown)
                        .disabled(!canMoveDown)
                        .opacity(canMoveDown ? 1 : 0.3)
                }
            }
        }
        .card()
        .accessibilityAction(named: "Move up") { if canMoveUp { moveUp() } }
        .accessibilityAction(named: "Move down") { if canMoveDown { moveDown() } }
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
                            .buttonStyle(TintButtonStyle(color: Theme.apricot))
                            .frame(minWidth: Theme.minTarget, minHeight: Theme.minTarget)
                    }
                    .listRowBackground(Theme.card)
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
                                .buttonStyle(TintButtonStyle(color: Theme.danger))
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
                .sideMargins(.all)
            }
            .scrollDismissesKeyboard(.interactively)
            .sheetBackground()
            .navigationTitle(existing == nil ? "New promise" : "Edit promise")
            .navigationBarTitleDisplayMode(.inline)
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
        .presentationBackground(Theme.elevated)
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
