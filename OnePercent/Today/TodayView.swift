import SwiftUI

/// The defining screen: date, the horizon, an honest count, today's promises.
struct TodayView: View {
    @Binding var tab: AppTab

    @Environment(AppStore.self) private var store
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var tinyPromise: Promise?
    /// While the tiny sheet is up, the sky holds its previous pose so the
    /// sheet never hides the rise.
    @State private var heldPose: HorizonPose?
    @State private var pendingFocus: UUID?
    @State private var showSettings = false
    @State private var awardDetail: AwardID?
    @State private var showAwardCollection = false
    @State private var announcementVisible = false
    @State private var announcementRun = 0
    @AccessibilityFocusState private var focusedPromise: UUID?

    var body: some View {
        GeometryReader { proxy in
            let screenHeight = proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
            ScrollView {
                VStack(spacing: 0) {
                    header
                    LiveHorizon(pose: heldPose ?? store.horizonPose, day: store.today)
                        .frame(height: HeroHeight.value(forScreenHeight: screenHeight))
                    content
                        .padding(.horizontal, Theme.sideMargin)
                        .padding(.top, 2)
                        .padding(.bottom, 28)
                }
            }
            .scrollIndicators(.hidden)
        }
        .screenBackground()
        .sheet(item: $tinyPromise, onDismiss: tinySheetDismissed) { promise in
            TinySheet(promise: promise) { confirmTiny(promise) }
                .onAppear { pendingFocus = promise.id }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(item: $awardDetail) { award in AwardDetailSheet(award: award) }
        .sheet(isPresented: $showAwardCollection) { AchievementCollection() }
        .onChange(of: store.today) { _, _ in
            heldPose = nil
            announcementVisible = false
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Formats.longDate(store.today))
                    .oneType(.labelEmphasis)
                    .foregroundStyle(palette.secondaryText)
                    .accessibilityAddTraits(.isHeader)
                if store.showsQuietLine {
                    Text(Moments.quietLine)
                        .oneType(.label)
                        .foregroundStyle(palette.secondaryText)
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: store.showsQuietLine)
            Spacer()
            IconButton(systemName: "gearshape", label: "Settings") { showSettings = true }
                .padding(.trailing, -10)
        }
        .padding(.leading, Theme.sideMargin)
        .padding(.trailing, Theme.sideMargin)
        .frame(minHeight: Theme.minTarget)
    }

    // MARK: Content

    @ViewBuilder
    private var content: some View {
        let copy = store.todayCopy
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .topLeading) {
                    Text(copy.headline)
                        .oneType(.editorial)
                        .foregroundStyle(Theme.ivory)
                        .fixedSize(horizontal: false, vertical: true)
                        .id(copy.headline)
                        .transition(.opacity)
                }
                .animation(
                    reduceMotion ? nil : .easeInOut(duration: 0.15).delay(copy.isFinal && heldPose == nil ? 0.15 : 0),
                    value: copy.headline
                )
                if let count = copy.count {
                    Text(count)
                        .oneType(.label, monospacedDigits: true)
                        .foregroundStyle(palette.secondaryText)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            let scheduled = store.scheduledToday
            if store.ledger.listedPromises.isEmpty {
                EmptyTodayCard(
                    text: "Choose one promise you can keep on an ordinary day.",
                    action: "Add a promise"
                ) { tab = .promises }
            } else if scheduled.isEmpty {
                EmptyTodayCard(
                    text: "Your promises rest today. You can change their days in Promises.",
                    action: "Open Promises"
                ) { tab = .promises }
            } else {
                VStack(spacing: Theme.cardSpacing) {
                    ForEach(scheduled) { promise in
                        PromiseCard(
                            promise: promise,
                            completion: store.completion(for: promise),
                            focus: $focusedPromise,
                            onFull: { completeFull(promise) },
                            onTiny: { tinyPromise = promise },
                            onUndo: { undo(promise) }
                        )
                    }
                }
            }

            announcement
        }
    }

    @ViewBuilder
    private var announcement: some View {
        if let text = Copy.awardAnnouncement(store.pendingAwards) {
            Button(action: openAnnouncement) {
                HStack(spacing: 10) {
                    Circle().fill(Theme.apricot).frame(width: 6, height: 6)
                    Text(text)
                        .oneType(.labelEmphasis)
                        .foregroundStyle(Theme.ivory)
                    Text("· View")
                        .oneType(.labelEmphasis)
                        .foregroundStyle(Theme.apricot)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: Theme.minTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(CardRowButtonStyle())
            .opacity(announcementVisible ? 1 : 0)
            .allowsHitTesting(announcementVisible)
            .accessibilityHidden(!announcementVisible)
            .accessibilityLabel("\(text). View")
        }
    }

    // MARK: Actions

    private func completeFull(_ promise: Promise) {
        guard store.completion(for: promise) == nil else { return }
        if store.complete(promise.id, variant: .full) != nil {
            scheduleAnnouncement()
        }
    }

    private func confirmTiny(_ promise: Promise) {
        let before = store.horizonPose
        heldPose = before
        pendingFocus = promise.id
        let recorded = store.complete(promise.id, variant: .tiny) != nil
        tinyPromise = nil
        if recorded {
            // Start the rise as the sheet slides away, from the pose the user last saw.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(120))
                releasePose()
            }
        } else {
            heldPose = nil
        }
    }

    private func releasePose() {
        guard heldPose != nil else { return }
        heldPose = nil
        scheduleAnnouncement()
    }

    /// Cancelling or swiping the sheet away leaves the count and sky untouched;
    /// either way focus returns to the promise that was operated.
    private func tinySheetDismissed() {
        releasePose()
        if let id = pendingFocus {
            pendingFocus = nil
            focusedPromise = id
        }
    }

    private func undo(_ promise: Promise) {
        guard let completion = store.completion(for: promise) else { return }
        store.undo(completion.id)
        if store.pendingAwards.isEmpty { announcementVisible = false }
        focusedPromise = promise.id
    }

    /// Lets the sunrise finish, then fades in the inline announcement over 140 ms.
    private func scheduleAnnouncement() {
        guard !store.pendingAwards.isEmpty else { return }
        announcementRun += 1
        let run = announcementRun
        announcementVisible = false
        Task { @MainActor in
            if !reduceMotion { try? await Task.sleep(for: .milliseconds(Int(SunMath.riseDuration * 1000))) }
            guard run == announcementRun, !store.pendingAwards.isEmpty else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) { announcementVisible = true }
        }
    }

    private func openAnnouncement() {
        let awards = store.pendingAwards
        store.clearAwardAnnouncement()
        announcementVisible = false
        if awards.count == 1 {
            awardDetail = awards[0]
        } else {
            showAwardCollection = true
        }
    }
}

private struct EmptyTodayCard: View {
    let text: String
    let action: String
    let perform: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(text)
                .oneType(.body)
                .foregroundStyle(palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button(action, action: perform)
                .buttonStyle(PillButtonStyle(kind: .quiet))
        }
        .card()
    }
}

/// Compact confirmation for the tiny version. The first line is the action itself.
struct TinySheet: View {
    let promise: Promise
    let onConfirm: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(promise.tiny)
                        .oneType(.editorial)
                        .foregroundStyle(Theme.ivory)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Counts as today's promise.")
                        .oneType(.label)
                        .foregroundStyle(palette.secondaryText)
                }
                .accessibilityElement(children: .combine)

                VStack(spacing: 6) {
                    Button("Mark as done", action: onConfirm)
                        .buttonStyle(PillButtonStyle(kind: .apricot))
                    Button("Not now") { dismiss() }
                        .oneType(.body)
                        .buttonStyle(TintButtonStyle())
                        .frame(maxWidth: .infinity, minHeight: Theme.minTarget)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(300), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .presentationBackground(Theme.elevated)
    }
}
