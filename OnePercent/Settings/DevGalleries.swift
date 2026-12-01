#if DEBUG
import SwiftUI

/// Deterministic stills of the hero storyboard: one-of-two → two-of-two at
/// F0, F4, F9, F18 and F30, rendered from the same layers as the live scene.
struct SunrisePoseGallery: View {
    private let poses: [(label: String, ms: Int)] = [("F0 · 0 ms", 0), ("F4 · 67 ms", 67), ("F9 · 150 ms", 150), ("F18 · 300 ms", 300), ("F30 · 500 ms", 500)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(poses, id: \.ms) { pose in
                    let t = Double(pose.ms) / 1000
                    let fraction = 0.5 + 0.5 * SunMath.riseTravel(elapsed: t)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(pose.label) · travel \(Int((SunMath.riseTravel(elapsed: t) * 100).rounded()))% · check \(Int((SunMath.checkProgress(elapsed: t) * 100).rounded()))%")
                            .oneType(.caption, monospacedDigits: true)
                            .foregroundStyle(Theme.lavender)
                        HorizonScene(pose: HorizonPose(fraction: fraction))
                            .frame(height: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                Text("Other states").oneType(.labelEmphasis).foregroundStyle(Theme.lavender)
                ForEach([("Before any promise is kept", HorizonPose.predawn), ("One of three", HorizonPose(fraction: 1.0 / 3)), ("Nothing scheduled", HorizonPose.neutralDay)], id: \.0) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.0).oneType(.caption).foregroundStyle(Theme.lavender)
                        HorizonScene(pose: item.1).frame(height: 176).clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
            .padding(Theme.sideMargin)
        }
        .screenBackground()
        .navigationTitle("Sunrise poses")
    }
}

/// The four award reveal poses: F0 silhouette, F4 25%, F9 80%, F13 opaque.
struct AwardRevealGallery: View {
    private let poses: [(String, Double)] = [("F0 · 0 ms", 0), ("F4 · 67 ms", 0.25), ("F9 · 150 ms", 0.8), ("F13 · 220 ms", 1)]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                ForEach(AwardID.allCases) { award in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(award.displayName).oneType(.labelEmphasis).foregroundStyle(Theme.ivory)
                        HStack(spacing: 8) {
                            ForEach(poses, id: \.0) { pose in
                                VStack(spacing: 4) {
                                    AwardArt(award: award, earned: true, size: 76, artOpacity: pose.1)
                                    Text(pose.0).oneType(.caption).foregroundStyle(Theme.lavender)
                                }
                            }
                        }
                        HStack(spacing: 16) {
                            AwardArt(award: award, earned: true, size: 48)
                            AwardArt(award: award, earned: true, size: 72)
                            AwardArt(award: award, earned: false, size: 72)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(Theme.sideMargin)
        }
        .screenBackground()
        .navigationTitle("Award reveal")
    }
}

#Preview("Sunrise poses") {
    NavigationStack { SunrisePoseGallery() }.preferredColorScheme(.dark)
}
#endif
