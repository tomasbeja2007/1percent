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

/// Shared geometry for every layer, so the camera, ridge masks and sun stay
/// registered across frames.
struct HorizonGeometry {
    let size: CGSize

    var radius: CGFloat { CGFloat(SunMath.radius(forSceneHeight: Double(size.height))) }
    var sunX: CGFloat { size.width * CGFloat(SunMath.anchorX) }
    var ridgeY: CGFloat { nearRidge(atUnit: SunMath.anchorX) * size.height }

    func sunCenter(fraction: Double) -> CGPoint {
        CGPoint(x: sunX, y: ridgeY + CGFloat(SunMath.centerOffset(fraction: fraction, radius: Double(radius))))
    }

    /// Foreground ridge height (fraction of scene height) at unit x.
    func nearRidge(atUnit x: Double) -> CGFloat {
        let t = 2 * Double.pi
        return CGFloat(0.745 + 0.040 * sin(t * (1.05 * x + 0.18)) + 0.020 * sin(t * (2.6 * x + 0.42)) + 0.007 * sin(t * (6.1 * x + 0.10)))
    }

    func farRidge(atUnit x: Double) -> CGFloat {
        let t = 2 * Double.pi
        return CGFloat(0.700 + 0.055 * sin(t * (0.8 * x + 0.55)) + 0.016 * sin(t * (2.3 * x + 0.05)))
    }

    func ridgePath(_ height: (Double) -> CGFloat, closed: Bool) -> Path {
        var path = Path()
        let steps = max(24, Int(size.width / 3))
        for i in 0...steps {
            let u = Double(i) / Double(steps)
            let point = CGPoint(x: CGFloat(u) * size.width, y: height(u) * size.height)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        if closed {
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.addLine(to: CGPoint(x: 0, y: size.height))
            path.closeSubpath()
        }
        return path
    }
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
            ZStack {
                SkyLayer(geometry: geometry)
                LightLayer(geometry: geometry, fraction: pose.fraction, warmth: warmth, neutral: pose.neutral)
                FarRidgeLayer(geometry: geometry)
                FarRidgeWarmth(geometry: geometry)
                    .opacity(0.3 + 0.7 * warmth)
                SunLayer(geometry: geometry, fraction: pose.fraction)
                NearRidgeLayer(geometry: geometry)
                RimLightLayer(geometry: geometry)
                    .opacity(0.22 + 0.78 * warmth)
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

            // Warm band along the horizon, widening as the sun rises.
            let bandOpacity = SunMath.bandOpacity(fraction: warmth) * (neutral ? 0.6 : 1)
            let halfWidth = CGFloat(SunMath.bandWidth(fraction: warmth)) * size.width * 0.5
            let halfHeight = (26 + 22 * CGFloat(warmth)) * size.height / 220
            var band = context
            band.translateBy(x: geometry.sunX, y: ridgeY - 4)
            band.scaleBy(x: halfWidth / halfHeight, y: 1)
            let bandRadius = halfHeight * 2
            band.fill(
                Path(ellipseIn: CGRect(x: -bandRadius, y: -bandRadius, width: bandRadius * 2, height: bandRadius * 2)),
                with: .radialGradient(Self.gaussian(Theme.apricot, peak: bandOpacity), center: .zero, startRadius: 0, endRadius: bandRadius)
            )

            // Glow around the disk. Lives in the sky layer only, behind the
            // ridges, so text and controls keep their contrast.
            let glowRadius = r * 3.2 * 2
            let glowPeak = 0.18 + 0.32 * warmth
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
                    Gradient(colors: [Theme.apricot.opacity(0.13), Theme.apricot.opacity(0)]),
                    center: CGPoint(x: geometry.sunX, y: geometry.ridgeY),
                    startRadius: 0, endRadius: size.width * 0.42
                )
            )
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
            let fadeTop = size.height * 0.88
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

/// Height of the hero: ~220 pt on regular phones, shorter on compact ones.
struct HeroHeight {
    static func value(forScreenHeight height: CGFloat) -> CGFloat {
        height < 700 ? 176 : (height > 900 ? 236 : 220)
    }
}
