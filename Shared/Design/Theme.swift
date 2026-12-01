import SwiftUI

/// Baseline design tokens from the brief. Adjust them together.
enum Theme {
    // MARK: Color

    static let canvas = Color(hex: 0x09090C)
    static let surface = Color(hex: 0x15151B)
    static let elevated = Color(hex: 0x1C1C24)
    /// Cards: lifted clearly off the canvas (and off sheets) with a faint edge.
    static let card = Color(hex: 0x1F1F27)
    /// Secondary buttons: a dark raised surface.
    static let raised = Color(hex: 0x2A2A33)
    static let ivory = Color(hex: 0xF6F2EA)
    static let lavender = Color(hex: 0xA8A6B2)
    /// Light ramp (brief v2): deep charcoal → warm charcoal → sunrise apricot.
    static let charcoal = Color(hex: 0x1A1A1F)
    static let warmCharcoal = Color(hex: 0x2A2520)
    /// Restrained copper hairlines on smoked-glass surfaces.
    static let copper = Color(hex: 0xB97A4E)
    static let apricot = Color(hex: 0xFFC18B)
    static let apricotDeep = Color(hex: 0xF2A36F)
    static let sunCore = Color(hex: 0xFFF1DE)
    static let skyTop = Color(hex: 0x0E0E11)
    static let ridgeNear = Color(hex: 0x111013)
    static let ridgeMid = Color(hex: 0x1D1B1D)
    static let ridgeFar = Color(hex: 0x2E2925)
    static let muted = Color(hex: 0x2A2724)
    static let danger = Color(hex: 0xE58A7B)

    /// Text and controls drawn on apricot.
    static let onApricot = Color(hex: 0x1C1612)

    // MARK: Geometry

    static let sideMargin: CGFloat = 20
    static let sectionSpacing: CGFloat = 20
    static let cardSpacing: CGFloat = 12
    static let cardPadding: CGFloat = 17
    static let cardRadius: CGFloat = 24
    static let minTarget: CGFloat = 44
    static let tabBarHeight: CGFloat = 58
}

extension Color {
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

// MARK: Side margins

private struct SideMarginKey: EnvironmentKey {
    static let defaultValue: CGFloat = Theme.sideMargin
}

extension EnvironmentValues {
    /// 20 pt on compact phones, 24 pt on larger ones. Set once at the root.
    var sideMargin: CGFloat {
        get { self[SideMarginKey.self] }
        set { self[SideMarginKey.self] = newValue }
    }
}

private struct SideMargins: ViewModifier {
    let edges: Edge.Set
    let adjust: CGFloat
    @Environment(\.sideMargin) private var margin

    func body(content: Content) -> some View {
        content.padding(edges, margin + adjust)
    }
}

extension View {
    func sideMargins(_ edges: Edge.Set = .horizontal, adjust: CGFloat = 0) -> some View {
        modifier(SideMargins(edges: edges, adjust: adjust))
    }
}

// MARK: Contrast-aware tokens

struct Palette {
    let contrast: ColorSchemeContrast

    var secondaryText: Color { contrast == .increased ? Color(hex: 0xD2D0DA) : Theme.lavender }
    var edge: Color { Color.white.opacity(contrast == .increased ? 0.24 : 0.09) }
    /// Copper hairline used sparingly where a surface needs definition.
    var copperLine: Color { Theme.copper.opacity(contrast == .increased ? 0.7 : 0.28) }
    var separator: Color { Color.white.opacity(contrast == .increased ? 0.20 : 0.07) }
    var controlStroke: Color { contrast == .increased ? Theme.ivory : Theme.lavender.opacity(0.7) }
}

extension EnvironmentValues {
    var palette: Palette { Palette(contrast: colorSchemeContrast) }
}

// MARK: Typography

/// SF Pro (or New York for `.serif`) at a brief-specified size that still
/// scales with Dynamic Type through the given text style.
struct ScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let design: Font.Design
    private let monospacedDigits: Bool

    init(size: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight, design: Font.Design, monospacedDigits: Bool) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
        self.weight = weight
        self.design = design
        self.monospacedDigits = monospacedDigits
    }

    func body(content: Content) -> some View {
        let font = Font.system(size: size, weight: weight, design: design)
        return content.font(monospacedDigits ? font.monospacedDigit() : font)
    }
}

enum TypeRole {
    case editorial      // 38 pt serif: only the welcome and the main Today headline
    case title          // 24 pt semibold SF: sheet leads and similar
    case figure         // 44 pt semibold SF: the one big number on Progress
    case screenTitle    // 32 pt bold
    case row            // 20 pt semibold
    case body           // 17 pt
    case bodyEmphasis   // 17 pt semibold
    case label          // 14 pt
    case labelEmphasis  // 14 pt semibold
    case caption        // 13 pt
    case tab            // 11 pt medium
}

extension View {
    func oneType(_ role: TypeRole, monospacedDigits: Bool = false) -> some View {
        let spec: (CGFloat, Font.TextStyle, Font.Weight, Font.Design) = {
            switch role {
            case .editorial: return (38, .largeTitle, .regular, .serif)
            case .title: return (24, .title2, .semibold, .default)
            case .figure: return (44, .largeTitle, .semibold, .default)
            case .screenTitle: return (32, .largeTitle, .bold, .default)
            case .row: return (20, .title3, .semibold, .default)
            case .body: return (17, .body, .regular, .default)
            case .bodyEmphasis: return (17, .body, .semibold, .default)
            case .label: return (14, .subheadline, .regular, .default)
            case .labelEmphasis: return (14, .subheadline, .semibold, .default)
            case .caption: return (13, .footnote, .regular, .default)
            case .tab: return (11, .caption2, .medium, .default)
            }
        }()
        return modifier(ScaledFont(size: spec.0, relativeTo: spec.1, weight: spec.2, design: spec.3, monospacedDigits: monospacedDigits))
    }
}
