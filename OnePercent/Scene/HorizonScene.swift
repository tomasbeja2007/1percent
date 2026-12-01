import SwiftUI
import UIKit

/// What the horizon shows. `fraction` is kept / scheduled; `neutral` is the
/// quiet scene for days with nothing scheduled.
struct HorizonPose: Equatable {
    var fraction: Double
    var neutral: Bool = false

    static let predawn = HorizonPose(fraction: 0)
    static let neutralDay = HorizonPose(fraction: 0.32, neutral: true)

    /// How much warm light the scene carries.
    var warmth: Double { neutral ? 0.18 : fraction }
}

/// The living centrepiece: a low sun over an open horizon. Built from a few
/// independent layers so completion can move the sun and change the light
/// separately. Static layers never redraw; nothing animates once settled.
struct HorizonScene: View {
    var pose: HorizonPose

    var body: some View {
        GeometryReader { proxy in
            let geometry = HorizonGeometry(size: proxy.size)
            let warmth = pose.warmth
            let light = SunMath.light(fraction: warmth)
            ZStack {
                SkyLayer(geometry: geometry)
                // Before anything is kept the sky is a touch deeper; the
                // hush lifts as the sun rises.
                Theme.skyTop.opacity(0.12 * (1 - warmth))
                SkyWarmthLayer(geometry: geometry)
                    .opacity(light)
                LightLayer(geometry: geometry, fraction: pose.fraction, warmth: warmth, neutral: pose.neutral)
                FarRidgeLayer(geometry: geometry)
                FarRidgeWarmth(geometry: geometry)
                    .opacity(light)
                MidRidgeLayer(geometry: geometry)
                SunLayer(geometry: geometry, fraction: pose.fraction)
                NearRidgeLayer(geometry: geometry)
                RimLightLayer(geometry: geometry)
                    .opacity(0.35 + 0.65 * light)
                GrainLayer()
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

// MARK: Layers

/// The supplied atmosphere plate, anchored to the bottom so its warm band
/// meets the ridges. Falls back to the palette if the asset is missing.
private struct SkyLayer: View {
    let geometry: HorizonGeometry

    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: Theme.skyTop, location: 0),
                    .init(color: Theme.charcoal, location: 0.45),
                    .init(color: Theme.warmCharcoal, location: 0.85),
                    .init(color: Theme.warmCharcoal, location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            if SkyPlate.available {
                Image(SkyPlate.name)
                    .resizable()
                    .scaledToFill()
                    .brightness(0.04)
                    .frame(width: geometry.size.width, height: geometry.size.height, alignment: .bottom)
                    .clipped()
            }
        }
    }
}

enum SkyPlate {
    static let name = "horizon-atmosphere"
    static let available = UIImage(named: name) != nil
}

private struct LightLayer: View {
    let geometry: HorizonGeometry
    let fraction: Double
    let warmth: Double
    let neutral: Bool

    var body: some View {
        Canvas { context, size in
            let r = geometry.radius
            let ridgeY = geometry.ridgeY
            let center = geometry.sunCenter(fraction: fraction)

            let light = SunMath.light(fraction: warmth)
            // Warm band along the horizon, widening as the sun rises.
            let bandOpacity = SunMath.bandOpacity(fraction: warmth) * (neutral ? 0.6 : 1)
            let halfWidth = CGFloat(SunMath.bandWidth(fraction: light)) * size.width * 0.5
            let halfHeight = (34 + 34 * CGFloat(light)) * size.height / 392
            var band = context
            band.translateBy(x: geometry.sunX, y: ridgeY - 4)
            band.scaleBy(x: halfWidth / halfHeight, y: 1)
            let bandRadius = halfHeight * 2
            band.fill(
                Path(ellipseIn: CGRect(x: -bandRadius, y: -bandRadius, width: bandRadius * 2, height: bandRadius * 2)),
                with: .radialGradient(Self.gaussian(Theme.apricot, peak: bandOpacity), center: .zero, startRadius: 0, endRadius: bandRadius)
            )

            // Wide, soft bloom that grows with the sun. Contained in the scene.
            let bloomRadius = size.width * CGFloat(0.24 + 0.22 * light) * 2
            let bloomPeak = 0.08 + 0.22 * light
            context.fill(
                Path(ellipseIn: CGRect(x: center.x - bloomRadius, y: center.y - bloomRadius, width: bloomRadius * 2, height: bloomRadius * 2)),
                with: .radialGradient(Self.gaussian(Theme.apricot, peak: bloomPeak), center: center, startRadius: 0, endRadius: bloomRadius)
            )

            // Glow around the disk. Lives in the sky layer only, behind the
            // ridges, so text and controls keep their contrast.
            let glowRadius = r * 2.6 * 2
            let glowPeak = 0.30 + 0.45 * light
            context.fill(
                Path(ellipseIn: CGRect(x: center.x - glowRadius, y: center.y - glowRadius, width: glowRadius * 2, height: glowRadius * 2)),
                with: .radialGradient(Self.gaussian(Theme.apricot, peak: glowPeak), center: center, startRadius: 0, endRadius: glowRadius)
            )
        }
    }

    /// Approximates exp(-(d/σ)²) with the gradient's end radius at 2σ.
    static func gaussian(_ color: Color, peak: Double) -> Gradient {
        Gradient(stops: [
            .init(color: color.opacity(peak), location: 0),
            .init(color: color.opacity(peak * 0.78), location: 0.25),
            .init(color: color.opacity(peak * 0.37), location: 0.5),
            .init(color: color.opacity(peak * 0.105), location: 0.75),
            .init(color: color.opacity(0), location: 1),
        ])
    }
}

/// Warm light rising from the horizon into the sky. Drawn at full strength;
/// the scene scales it with the day's warmth.
private struct SkyWarmthLayer: View {
    let geometry: HorizonGeometry

    var body: some View {
        Canvas { context, size in
            let warm = Color(hex: 0x9F7B5B)
            let top = geometry.ridgeY * 0.05
            context.fill(
                Path(CGRect(x: 0, y: 0, width: size.width, height: geometry.ridgeY + 2)),
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: warm.opacity(0), location: 0),
                        .init(color: warm.opacity(0.32 * 0.10), location: 0.35),
                        .init(color: warm.opacity(0.32 * 0.33), location: 0.6),
                        .init(color: warm.opacity(0.32 * 0.70), location: 0.85),
                        .init(color: warm.opacity(0.32), location: 1),
                    ]),
                    startPoint: CGPoint(x: 0, y: top),
                    endPoint: CGPoint(x: 0, y: geometry.ridgeY)
                )
            )
        }
    }
}

private struct FarRidgeLayer: View {
    let geometry: HorizonGeometry

    var body: some View {
        Canvas { context, _ in
            context.fill(geometry.ridgePath({ geometry.farRidge(atUnit: $0) }, closed: true), with: .color(Theme.ridgeFar))
        }
    }
}

/// Atmospheric warmth on the far ridge near the sun.
private struct FarRidgeWarmth: View {
    let geometry: HorizonGeometry

    var body: some View {
        Canvas { context, size in
            context.fill(
                geometry.ridgePath({ geometry.farRidge(atUnit: $0) }, closed: true),
                with: .radialGradient(
                    Gradient(colors: [Theme.apricot.opacity(0.18), Theme.apricot.opacity(0)]),
                    center: CGPoint(x: geometry.sunX, y: geometry.ridgeY),
                    startRadius: 0, endRadius: size.width * 0.42
                )
            )
        }
    }
}

/// The middle tone between the far range and the near ridge.
private struct MidRidgeLayer: View {
    let geometry: HorizonGeometry

    var body: some View {
        Canvas { context, _ in
            context.fill(geometry.ridgePath({ geometry.midRidge(atUnit: $0) }, closed: true), with: .color(Theme.ridgeMid))
        }
    }
}

private struct SunLayer: View {
    let geometry: HorizonGeometry
    let fraction: Double

    var body: some View {
        Canvas { context, _ in
            let r = geometry.radius
            let c = geometry.sunCenter(fraction: fraction)
            context.fill(
                Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: Theme.sunCore, location: 0),
                        .init(color: Theme.apricot, location: 0.75),
                        .init(color: Theme.apricotDeep, location: 1),
                    ]),
                    center: CGPoint(x: c.x - r * 0.2, y: c.y - r * 0.2), startRadius: 0, endRadius: r * 1.15
                )
            )
        }
    }
}

private struct NearRidgeLayer: View {
    let geometry: HorizonGeometry

    var body: some View {
        Canvas { context, size in
            let path = geometry.ridgePath({ geometry.nearRidge(atUnit: $0) }, closed: true)
            context.fill(path, with: .linearGradient(
                Gradient(colors: [Theme.ridgeNear, Theme.canvas]),
                startPoint: CGPoint(x: 0, y: geometry.ridgeY - 10),
                endPoint: CGPoint(x: 0, y: size.height)
            ))
            // The hero fades into the canvas at the bottom.
            let fadeTop = size.height * 0.90
            context.fill(
                Path(CGRect(x: 0, y: fadeTop, width: size.width, height: size.height - fadeTop)),
                with: .linearGradient(Gradient(colors: [Theme.canvas.opacity(0), Theme.canvas]),
                                      startPoint: CGPoint(x: 0, y: fadeTop), endPoint: CGPoint(x: 0, y: size.height))
            )
        }
    }
}

/// A thin warm edge on the near ridge, brightest where the sun meets it.
private struct RimLightLayer: View {
    let geometry: HorizonGeometry

    var body: some View {
        Canvas { context, size in
            var edge = geometry.ridgePath({ geometry.nearRidge(atUnit: $0) }, closed: false)
            edge = edge.offsetBy(dx: 0, dy: 0.6)
            context.stroke(
                edge,
                with: .radialGradient(
                    Gradient(colors: [Theme.apricot.opacity(0.45), Theme.apricot.opacity(0)]),
                    center: CGPoint(x: geometry.sunX, y: geometry.ridgeY),
                    startRadius: 0, endRadius: size.width * 0.3
                ),
                lineWidth: 1.2
            )
        }
    }
}

/// Very subtle static grain from a cached, deterministic tile.
private struct GrainLayer: View {
    var body: some View {
        Canvas { context, size in
            guard let tile = GrainTile.image else { return }
            context.opacity = 0.035
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .tiledImage(Image(uiImage: tile), scale: 0.5))
        }
        .allowsHitTesting(false)
    }
}

enum GrainTile {
    static let image: UIImage? = {
        let side = 128
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        var bytes = [UInt8](repeating: 255, count: side * side * 4)
        for i in 0..<(side * side) {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            let v = UInt8(truncatingIfNeeded: state >> 56)
            bytes[i * 4] = v
            bytes[i * 4 + 1] = v
            bytes[i * 4 + 2] = v
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let cg = CGImage(
                width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
              )
        else { return nil }
        return UIImage(cgImage: cg)
    }()
}

/// The hero is the centerpiece: a little under half the screen; less on compact
/// phones so the first promise and both completion paths stay in view.
struct HeroHeight {
    static func value(forScreenHeight height: CGFloat) -> CGFloat {
        (height * (height < 700 ? 0.38 : 0.46)).rounded()
    }
}
