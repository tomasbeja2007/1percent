import SwiftUI

/// The locked 1% palette: monochrome obsidian, smoked silver and pearl white.
/// No purple, mint, green or iridescent tint is defined anywhere in the app.
enum OnePercentTheme {
    // MARK: Surfaces
    static let obsidian = Color(hex: 0x09090B)
    static let raised = Color(hex: 0x121215)
    static let glassFill = Color.white.opacity(0.05)
    static let hairline = Color.white.opacity(0.11)
    static let divider = Color.white.opacity(0.07)
    static let dockFill = Color(hex: 0x141417)

    // MARK: Text & ink
    static let pearl = Color(hex: 0xF4F4F6)
    static let silver = Color(hex: 0xA1A1AA)
    static let dim = Color(hex: 0x52525B)

    // MARK: Orb materials
    static let orbCoreDeep = Color(hex: 0x050507)
    static let orbCoreEdge = Color(hex: 0x16161B)
    static let rimBounce = Color(hex: 0xE4E4E7)

    /// Pearl-silver fill for checks, selected chips and the main button. Neutral greys only.
    static let pearlFill = LinearGradient(
        colors: [Color(hex: 0xFAFAFA), Color(hex: 0xE4E4E7), Color(hex: 0xCDCDD2)],
        startPoint: .top,
        endPoint: .bottom
    )

    /// Compact geometry: tight corners, full pills only for the dock's active state.
    enum Radius {
        static let card: CGFloat = 14
        static let control: CGFloat = 12
        static let chip: CGFloat = 7
        static let tile: CGFloat = 8
    }

    enum Spacing {
        static let screen: CGFloat = 18
        static let dockClearance: CGFloat = 96
    }

    /// Minimum tap height for rows and buttons, however compact they look.
    static let tapHeight: CGFloat = 44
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

// MARK: - Typography
// Apple's New York (the system serif) for big words: day names, screen titles,
// questions and big numbers. SF Pro for everything else.

extension Font {
    static let opDisplay = Font.system(size: 30, weight: .regular, design: .serif)
    static let opTitle = Font.system(size: 22, weight: .regular, design: .serif)
    static let opHeadline = Font.system(size: 15, weight: .semibold)
    static let opBody = Font.system(size: 15, weight: .regular)
    static let opRowTitle = Font.system(size: 14, weight: .medium)
    static let opCaption = Font.system(size: 12, weight: .regular)
    static let opEyebrow = Font.system(size: 10, weight: .semibold)

    /// Kept for older call sites; the same as `opDisplay`.
    static let opLargeTitle = opDisplay

    /// Serif numerals for stats and percentages.
    static func opNumber(_ size: CGFloat) -> Font {
        .system(size: size, weight: .regular, design: .serif)
    }
}

extension View {
    /// Small tracked capitals used for labels such as "MORNING · 2" and "FOCUS TIMER".
    func eyebrowStyle(_ color: Color = OnePercentTheme.silver) -> some View {
        font(.opEyebrow)
            .tracking(1.6)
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

    /// The standard card: used only for things you act on as a unit.
    func obsidianCard() -> some View {
        obsidianGlass(RoundedRectangle(cornerRadius: OnePercentTheme.Radius.card, style: .continuous))
    }

    /// The obsidian ground with Opal-style light from above. `glow` (0...1)
    /// brightens the haze, e.g. with today's progress.
    func hazeBackground(_ glow: Double = 0) -> some View {
        background { HazeBackground(glow: glow).ignoresSafeArea() }
    }
}

/// Near-black ground lit softly from the top of the screen.
struct HazeBackground: View {
    var glow: Double = 0

    var body: some View {
        ZStack {
            OnePercentTheme.obsidian
            RadialGradient(
                colors: [Color.white.opacity(0.085 + 0.06 * glow), Color.white.opacity(0)],
                center: UnitPoint(x: 0.5, y: -0.12),
                startRadius: 0,
                endRadius: 460
            )
        }
        .animation(OnePercentMotion.checkIn, value: glow)
    }
}
