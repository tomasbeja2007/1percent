import SwiftUI
import WidgetKit

/// A sun over a horizon line, drawn with plain shapes so it works in every
/// widget rendering mode (full colour, accented, vibrant Lock Screen).
/// The sun rises with `fraction`, using the same curve as the Today scene.
struct SunGlyph: View {
    var fraction: Double
    /// Full colour uses apricot; tinted contexts use the foreground style.
    var fullColor: Bool = true
    var lineWidth: CGFloat = 1.5

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let lineY = h * 0.72
            let r = min(w, h) * 0.24
            let f = SunMath.clamp(fraction)
            let cy = lineY + r * CGFloat(0.84 - 2.04 * f)
            ZStack {
                // Sun, visible only above the horizon.
                ZStack {
                    if f <= 0.001 {
                        Circle()
                            .stroke(lineWidth: lineWidth)
                            .frame(width: r * 2, height: r * 2)
                            .position(x: w / 2, y: lineY)
                            .opacity(0.6)
                    } else {
                        Circle()
                            .fill(fullColor ? AnyShapeStyle(Theme.apricot) : AnyShapeStyle(.primary))
                            .frame(width: r * 2, height: r * 2)
                            .position(x: w / 2, y: cy)
                    }
                }
                .mask(Rectangle().frame(width: w, height: lineY).position(x: w / 2, y: lineY / 2))
                .widgetAccentable()

                Rectangle()
                    .fill(fullColor ? AnyShapeStyle(Theme.lavender.opacity(0.7)) : AnyShapeStyle(.primary))
                    .frame(width: w * 0.86, height: lineWidth)
                    .position(x: w / 2, y: lineY + lineWidth / 2)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The widget-sized horizon: charcoal sky, a warm band that widens with the
/// day's completion, the near ridge and the sun. Static; it only changes
/// when the timeline does.
struct MiniHorizon: View {
    var fraction: Double
    var neutral: Bool = false

    var body: some View {
        GeometryReader { proxy in
            let geometry = HorizonGeometry(size: proxy.size)
            let warmth = neutral ? 0.18 : SunMath.clamp(fraction)
            let center = geometry.sunCenter(fraction: neutral ? 0.32 : fraction)
            let r = geometry.radius
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: Theme.skyTop, location: 0),
                        .init(color: Theme.charcoal, location: 0.5),
                        .init(color: Theme.warmCharcoal, location: 0.9),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                // Warm bloom, contained in the scene.
                RadialGradient(
                    colors: [Theme.apricot.opacity(0.10 + 0.40 * warmth), Theme.apricot.opacity(0)],
                    center: UnitPoint(x: center.x / max(proxy.size.width, 1), y: geometry.ridgeY / max(proxy.size.height, 1)),
                    startRadius: 0,
                    endRadius: proxy.size.width * CGFloat(0.35 + 0.45 * warmth)
                )
                Circle()
                    .fill(RadialGradient(colors: [Theme.sunCore, Theme.apricot], center: .center, startRadius: 0, endRadius: r))
                    .frame(width: r * 2, height: r * 2)
                    .position(center)
                geometry.ridgePath({ geometry.nearRidge(atUnit: $0) }, closed: true)
                    .fill(LinearGradient(colors: [Theme.ridgeNear, Theme.canvas], startPoint: .top, endPoint: .bottom))
            }
        }
        .accessibilityHidden(true)
    }
}
