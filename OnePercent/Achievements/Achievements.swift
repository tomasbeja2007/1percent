import SwiftUI
import UIKit

/// An award object. Earned: the original artwork. Locked: the same artwork's
/// alpha used as a muted silhouette, with a lock.
struct AwardArt: View {
    let award: AwardID
    let earned: Bool
    let size: CGFloat
    var artOpacity: Double = 1

    private var hasAsset: Bool { UIImage(named: award.assetName) != nil }

    var body: some View {
        ZStack {
            if hasAsset {
                Image(award.assetName)
                    .resizable()
                    .renderingMode(.template)
                    .interpolation(.high)
                    .scaledToFit()
                    .foregroundStyle(Theme.muted)
                if earned {
                    Image(award.assetName)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .opacity(artOpacity)
                }
            } else {
                Circle()
                    .fill(earned ? Theme.warmCharcoal : Theme.muted)
                    .padding(size * 0.2)
                    .overlay(Circle().strokeBorder(Theme.copper.opacity(earned ? 0.6 : 0.2), lineWidth: 1).padding(size * 0.2))
            }
            if !earned {
                Image(systemName: "lock.fill")
                    .font(.system(size: max(10, size * 0.13), weight: .semibold))
                    .foregroundStyle(Theme.lavender)
                    .offset(y: size * 0.02)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

extension Ledger {
    /// Most recently earned award, by earned date then catalogue order.
    var latestAward: AwardRecord? {
        awards.max { lhs, rhs in
            lhs.earnedDay != rhs.earnedDay
                ? lhs.earnedDay < rhs.earnedDay
                : (AwardID.allCases.firstIndex(of: lhs.id) ?? 0) < (AwardID.allCases.firstIndex(of: rhs.id) ?? 0)
        }
    }
}

private func awardAccessibilityLabel(_ award: AwardID, record: AwardRecord?) -> String {
    if let record {
        return "\(award.displayName). Earned \(Formats.mediumDate(record.earnedDay))."
    }
    return "\(award.displayName). Locked. \(award.criterion)"
}

// MARK: Detail

/// The earned object at 180 pt with its name, criterion and first-earned date.
/// The first time an earned detail opens, the artwork resolves over the
/// silhouette in ~220 ms. Later openings land directly on the finished art.
struct AwardDetailView: View {
    let award: AwardID

    @Environment(AppStore.self) private var store
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var artOpacity: Double = 1
    @State private var didStart = false

    private var record: AwardRecord? { store.ledger.awardRecord(award) }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                AwardArt(award: award, earned: record != nil, size: 180, artOpacity: artOpacity)
                    .padding(.top, 24)
                VStack(spacing: 8) {
                    Text(award.displayName)
                        .oneType(.screenTitle)
                        .foregroundStyle(Theme.ivory)
                        .accessibilityAddTraits(.isHeader)
                    Text(award.criterion)
                        .oneType(.body)
                        .foregroundStyle(palette.secondaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if let record {
                        Text("First earned \(Formats.mediumDate(record.earnedDay))")
                            .oneType(.label)
                            .foregroundStyle(Theme.apricot)
                    } else {
                        Text("Not yet earned")
                            .oneType(.label)
                            .foregroundStyle(palette.secondaryText)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            .padding(.horizontal, Theme.sideMargin)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity)
        }
        .screenBackground()
        .onAppear(perform: startRevealIfNeeded)
    }

    private func startRevealIfNeeded() {
        guard !didStart else { return }
        didStart = true
        guard record != nil, !store.ledger.revealedAwards.contains(award) else { return }
        store.markRevealed(award)
        guard !reduceMotion else { return }
        // F0 silhouette → F4 25% → F9 80% → F13 opaque.
        artOpacity = 0
        withAnimation(.linear(duration: 0.067)) {
            artOpacity = 0.25
        } completion: {
            withAnimation(.linear(duration: 0.083)) {
                artOpacity = 0.8
            } completion: {
                withAnimation(.easeOut(duration: 0.07)) { artOpacity = 1 }
            }
        }
    }
}

struct AwardDetailSheet: View {
    let award: AwardID
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AwardDetailView(award: award)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }.tint(Theme.apricot)
                    }
                }
                .toolbarBackground(Theme.canvas, for: .navigationBar)
        }
        .presentationBackground(Theme.canvas)
        .presentationDragIndicator(.visible)
    }
}

// MARK: Collection

/// Every keepsake: three columns on wider phones, two on compact ones, and a
/// labelled list at accessibility text sizes.
struct AchievementCollection: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.palette) private var palette

    var body: some View {
        NavigationStack {
            ScrollView {
                if typeSize.isAccessibilitySize {
                    VStack(spacing: Theme.cardSpacing) {
                        ForEach(AwardID.allCases) { award in
                            NavigationLink(value: award) { listRow(award) }
                                .buttonStyle(CardRowButtonStyle())
                        }
                    }
                    .padding(Theme.sideMargin)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 18) {
                        ForEach(AwardID.allCases) { award in
                            NavigationLink(value: award) { tile(award) }
                                .buttonStyle(CardRowButtonStyle())
                        }
                    }
                    .padding(Theme.sideMargin)
                }
            }
            .screenBackground()
            .navigationTitle("Achievements")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.canvas, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.tint(Theme.apricot)
                }
            }
            .navigationDestination(for: AwardID.self) { award in
                AwardDetailView(award: award)
                    .navigationTitle(award.displayName)
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
        .presentationBackground(Theme.canvas)
    }

    private func tile(_ award: AwardID) -> some View {
        let record = store.ledger.awardRecord(award)
        return VStack(spacing: 8) {
            AwardArt(award: award, earned: record != nil, size: 72)
            Text(award.displayName)
                .oneType(.caption)
                .foregroundStyle(record != nil ? Theme.ivory : palette.secondaryText)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 120)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(awardAccessibilityLabel(award, record: record))
        .accessibilityAddTraits(.isButton)
    }

    private func listRow(_ award: AwardID) -> some View {
        let record = store.ledger.awardRecord(award)
        return HStack(spacing: 14) {
            AwardArt(award: award, earned: record != nil, size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(award.displayName).oneType(.bodyEmphasis).foregroundStyle(Theme.ivory)
                Text(record.map { "Earned \(Formats.mediumDate($0.earnedDay))" } ?? award.criterion)
                    .oneType(.label)
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .card()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(awardAccessibilityLabel(award, record: record))
        .accessibilityAddTraits(.isButton)
    }
}

/// Progress section: the most recent keepsake and a way into the collection.
struct AchievementsSection: View {
    @Environment(AppStore.self) private var store
    @Environment(\.palette) private var palette
    @State private var showCollection = false
    @State private var detail: AwardID?

    var body: some View {
        let latest = store.ledger.latestAward
        let award = latest?.id ?? .firstLight
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionLabel(text: "Achievements")
                Spacer()
                Button("View all") { showCollection = true }
                    .oneType(.labelEmphasis)
                    .buttonStyle(TintButtonStyle(color: Theme.apricot, pressedColor: Theme.ivory))
                    .frame(minHeight: Theme.minTarget)
            }
            Button { detail = award } label: {
                HStack(spacing: 16) {
                    AwardArt(award: award, earned: latest != nil, size: 72)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(award.displayName)
                            .oneType(.bodyEmphasis)
                            .foregroundStyle(Theme.ivory)
                        Text(latest.map { "Earned \(Formats.mediumDate($0.earnedDay))" } ?? award.criterion)
                            .oneType(.label)
                            .foregroundStyle(palette.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("\(store.ledger.awards.count) of \(AwardID.allCases.count) earned")
                            .oneType(.caption, monospacedDigits: true)
                            .foregroundStyle(palette.secondaryText)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.secondaryText)
                        .accessibilityHidden(true)
                }
                .card()
                .contentShape(Rectangle())
            }
            .buttonStyle(CardRowButtonStyle())
            .accessibilityLabel(awardAccessibilityLabel(award, record: latest))
        }
        .sheet(isPresented: $showCollection) { AchievementCollection() }
        .sheet(item: $detail) { AwardDetailSheet(award: $0) }
    }
}
