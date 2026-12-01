import SwiftUI
import PhotosUI
import UIKit

/// Three short, visually continuous screens under one horizon, so Today feels
/// like a place the user arrives at rather than a new screen.
struct OnboardingFlow: View {
    enum Step: Int { case welcome, identity, promise }
    enum Choice: Hashable { case preset(String), custom }

    @Environment(AppStore.self) private var store
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step: Step = .welcome
    @State private var choice: Choice?
    @State private var draft = PromiseDraft()
    @State private var bandRevealed = false
    @State private var noteOpen = false
    @State private var noteText = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var photoJPEG: Data?

    var body: some View {
        GeometryReader { proxy in
            let screenHeight = proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
            VStack(spacing: 0) {
                topBar
                // The same sky and sun pose carries through every step.
                HorizonScene(pose: .predawn)
                    .frame(height: HeroHeight.value(forScreenHeight: screenHeight))
                    // Readable copy and an enabled button from the first frame;
                    // only the faint predawn band fades in, once.
                    .overlay(Theme.canvas.opacity(bandRevealed ? 0 : 0.55))
                ZStack {
                    switch step {
                    case .welcome: welcome.transition(.opacity)
                    case .identity: identityStep.transition(.opacity)
                    case .promise: promiseStep.transition(.opacity)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .screenBackground()
        .onAppear {
            guard !bandRevealed else { return }
            if reduceMotion {
                bandRevealed = true
            } else {
                withAnimation(.easeOut(duration: 0.32)) { bandRevealed = true }
            }
        }
    }

    // MARK: Chrome

    private var topBar: some View {
        HStack {
            if step != .welcome {
                Button {
                    go(to: Step(rawValue: step.rawValue - 1) ?? .welcome)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: Theme.minTarget, height: Theme.minTarget)
                }
                .buttonStyle(TintButtonStyle())
                .accessibilityLabel("Back")
            }
            Spacer()
        }
        .padding(.horizontal, Theme.sideMargin - 10)
        .frame(height: Theme.minTarget)
    }

    private func go(to next: Step) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { step = next }
    }

    // MARK: 1 · Who do you want to become?

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("One Percent")
                        .oneType(.labelEmphasis)
                        .foregroundStyle(Theme.apricot)
                    Text("Who do you want to become?")
                        .oneType(.editorial)
                        .foregroundStyle(Theme.ivory)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("Pick one small promise and keep it on ordinary days. \(Copy.tagline)")
                        .oneType(.body)
                        .foregroundStyle(palette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    if let seasonal = Copy.seasonalWelcome(on: store.today) {
                        Text(seasonal)
                            .oneType(.label)
                            .foregroundStyle(palette.secondaryText)
                    }
                }
                .padding(.horizontal, Theme.sideMargin)
                .padding(.top, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            Button("Choose my first promise") { go(to: .identity) }
                .buttonStyle(PillButtonStyle(kind: .ivory))
                .padding(.horizontal, Theme.sideMargin)
                .padding(.bottom, 12)
        }
    }

    // MARK: 2 · Identity

    private var identityStep: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Who do you want to become?")
                        .oneType(.screenTitle)
                        .foregroundStyle(Theme.ivory)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    VStack(spacing: 10) {
                        ForEach(IdentityPreset.all) { preset in
                            IdentityRow(title: preset.identity, isSelected: choice == .preset(preset.id)) {
                                choice = .preset(preset.id)
                                draft = PromiseDraft(preset: preset)
                            }
                        }
                        IdentityRow(title: "Write my own", isSelected: choice == .custom) {
                            if choice != .custom {
                                choice = .custom
                                draft = PromiseDraft()
                                draft.identity = "Someone who "
                            }
                        }
                    }
                    if choice != nil {
                        noteForLater
                    }
                }
                .padding(.horizontal, Theme.sideMargin)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }
            Button("Continue") { go(to: .promise) }
                .buttonStyle(PillButtonStyle(kind: .ivory))
                .disabled(choice == nil)
                .padding(.horizontal, Theme.sideMargin)
                .padding(.bottom, 12)
        }
    }

    // MARK: Note for later

    /// One quiet option. No instructions, no count, no confirmation.
    @ViewBuilder
    private var noteForLater: some View {
        if !noteOpen {
            Button("Want to leave a note for later?") {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { noteOpen = true }
            }
            .oneType(.body)
            .buttonStyle(TintButtonStyle(color: palette.secondaryText, pressedColor: Theme.ivory))
            .frame(minHeight: Theme.minTarget)
            .padding(.top, 4)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                TextField("Anything you want to remember.", text: $noteText, axis: .vertical)
                    .oneType(.body)
                    .foregroundStyle(Theme.ivory)
                    .tint(Theme.apricot)
                    .lineLimit(3...8)
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Theme.elevated)
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(palette.edge, lineWidth: 1))
                    )
                    .accessibilityLabel("Note for later")
                HStack(spacing: 14) {
                    if let photoJPEG, let image = UIImage(data: photoJPEG) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 52, height: 52)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .accessibilityLabel("Chosen photo")
                        Button("Remove") {
                            self.photoJPEG = nil
                            photoItem = nil
                        }
                        .oneType(.label)
                        .buttonStyle(TintButtonStyle())
                        .frame(minHeight: Theme.minTarget)
                    } else {
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label("Add a photo", systemImage: "photo")
                                .oneType(.label)
                                .foregroundStyle(palette.secondaryText)
                                .frame(minHeight: Theme.minTarget)
                        }
                    }
                }
            }
            .transition(.opacity)
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task { @MainActor in
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        photoJPEG = NotePhoto.jpeg(from: data)
                    }
                }
            }
        }
    }

    // MARK: 3 · The promise

    private var promiseStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Your first promise")
                    .oneType(.screenTitle)
                    .foregroundStyle(Theme.ivory)
                    .accessibilityAddTraits(.isHeader)
                if choice == .custom {
                    LabeledField(label: "Who I want to become", placeholder: "Someone who…", text: $draft.identity)
                }
                LabeledField(
                    label: "Full promise",
                    placeholder: "Read 10 pages",
                    text: $draft.full,
                    hint: "Specific enough that you know when it's done."
                )
                LabeledField(
                    label: "Tiny version",
                    placeholder: "Read one page",
                    text: $draft.tiny,
                    hint: "The same promise, small enough for a difficult day. It counts."
                )
                ScheduleField(schedule: $draft.schedule)
                ReminderField(remind: $draft.remind, time: $draft.reminderTime)
            }
            .padding(.horizontal, Theme.sideMargin)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            Button("Start today", action: finish)
                .buttonStyle(PillButtonStyle(kind: .apricot))
                .disabled(!draft.isValid)
                .padding(.horizontal, Theme.sideMargin)
                .padding(.vertical, 10)
                .background(Theme.canvas.opacity(0.94))
        }
    }

    private func finish() {
        var identity = draft.identity.trimmingCharacters(in: .whitespacesAndNewlines)
        if identity.lowercased() == "someone who" { identity = "" }
        let finished = store.finishOnboarding(
            identity: identity,
            full: draft.full,
            tiny: draft.tiny,
            schedule: draft.schedule,
            reminder: draft.reminder
        )
        // Kept without a word; it comes back on the 30th day of practice.
        if finished, noteOpen { store.saveNote(text: noteText, photoJPEG: photoJPEG) }
    }
}

/// A dark full-width row. Selection gains a check at once; border and fill ease in over 140 ms.
private struct IdentityRow: View {
    let title: String
    let isSelected: Bool
    let select: () -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: select) {
            HStack(spacing: 12) {
                Text(title)
                    .oneType(.bodyEmphasis)
                    .foregroundStyle(Theme.ivory)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(isSelected ? Theme.apricot : palette.controlStroke)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(minHeight: 60)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(isSelected ? Theme.warmCharcoal : Theme.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(isSelected ? Theme.apricot.opacity(0.55) : palette.edge, lineWidth: 1)
                    )
                    .animation(.easeOut(duration: 0.14), value: isSelected)
            }
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(CardRowButtonStyle())
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
