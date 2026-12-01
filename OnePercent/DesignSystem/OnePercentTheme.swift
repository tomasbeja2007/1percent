import SwiftUI

/// The locked 1% palette: monochrome obsidian, smoked silver and pearl white.
/// No purple, mint, green or iridescent tint is defined anywhere in the app.
enum OnePercentTheme {
    // MARK: Surfaces
    static let obsidian = Color(hex: 0x09090B)
    static let glassFill = Color.white.opacity(0.05)
    static let hairline = Color.white.opacity(0.11)
    static let dockFill = Color(hex: 0x131316)

    // MARK: Text & ink
    static let pearl = Color(hex: 0xF4F4F6)
    static let silver = Color(hex: 0xA1A1AA)
    static let dim = Color(hex: 0x52525B)

    // MARK: Orb materials
    static let orbCoreDeep = Color(hex: 0x050507)
    static let orbCoreEdge = Color(hex: 0x16161B)
    static let rimBounce = Color(hex: 0xE4E4E7)

    /// Pearl-silver fill for checked circles and lit pills. Neutral greys only.
    static let pearlFill = LinearGradient(
        colors: [Color(hex: 0xFAFAFA), Color(hex: 0xE4E4E7), Color(hex: 0xC8C8CC)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    enum Radius {
        static let card: CGFloat = 26
        static let pill: CGFloat = 22
    }

    enum Spacing {
        static let screen: CGFloat = 20
        static let dockClearance: CGFloat = 112
    }
}

extension Color {
    /// sRGB colour from a 0xRRGGBB literal.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

// MARK: - Typography (native SF Pro only)

extension Font {
    static let opLargeTitle = Font.system(size: 34, weight: .bold)
    static let opTitle = Font.system(size: 22, weight: .semibold)
    static let opHeadline = Font.system(size: 17, weight: .semibold)
    static let opBody = Font.system(size: 17, weight: .regular)
    static let opRowTitle = Font.system(size: 17, weight: .medium)
    static let opCaption = Font.system(size: 13, weight: .regular)
    static let opEyebrow = Font.system(size: 12, weight: .medium)
}

extension View {
    /// Small tracked capitals used for labels such as "1% DAILY" and "FOCUS TIMER".
    func eyebrowStyle(_ color: Color = OnePercentTheme.silver) -> some View {
        font(.opEyebrow)
            .tracking(2.2)
            .textCase(.uppercase)
            .foregroundStyle(color)
    }

    /// Frosted obsidian glass: 5% white fill over a dark material with an 11% hairline.
    func obsidianGlass<S: InsettableShape>(_ shape: S) -> some View {
        background {
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(OnePercentTheme.obsidian.opacity(0.55))
                shape.fill(OnePercentTheme.glassFill)
            }
            .environment(\.colorScheme, .dark)
        }
        .overlay {
            shape.strokeBorder(OnePercentTheme.hairline, lineWidth: 1)
        }
    }

    func obsidianCard() -> some View {
        obsidianGlass(RoundedRectangle(cornerRadius: OnePercentTheme.Radius.card, style: .continuous))
    }
}
