import SwiftUI
import UIKit

/// On the 30th, 100th and 365th day of practice: whatever they left on the
/// first day, the date, and the count. Nothing else. A quiet fade in and out.
struct MilestoneView: View {
    let days: Int
    let close: () -> Void

    @Environment(AppStore.self) private var store
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if let url = store.notePhotoURL(), let image = UIImage(contentsOfFile: url.path) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                            .frame(maxWidth: .infinity)
                            .accessibilityLabel("Your photo")
                    }
                    if let text = store.ledger.note?.text, !text.isEmpty {
                        Text(text)
                            .oneType(.editorial)
                            .foregroundStyle(Theme.ivory)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Formats.mediumDate(store.today))
                            .oneType(.label)
                            .foregroundStyle(palette.secondaryText)
                        Text(Moments.practicedLine(days))
                            .oneType(.bodyEmphasis, monospacedDigits: true)
                            .foregroundStyle(Theme.ivory)
                    }
                    .accessibilityElement(children: .combine)
                }
                .padding(.horizontal, Theme.sideMargin + 4)
                .padding(.top, 72)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)

            Button("Close", action: close)
                .buttonStyle(PillButtonStyle(kind: .quiet))
                .padding(.horizontal, Theme.sideMargin)
                .padding(.bottom, 16)
        }
        .background(Theme.canvas.ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
    }
}

enum NotePhoto {
    /// Downscales a picked photo to at most `maxDimension` px on the long side.
    static func jpeg(from data: Data, maxDimension: CGFloat = 1600) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let longest = max(image.size.width, image.size.height)
        let scale = min(1, maxDimension / max(longest, 1))
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: 0.85)
    }
}
