import SwiftUI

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
        return CGFloat(0.800 + 0.032 * sin(t * (1.05 * x + 0.18)) + 0.016 * sin(t * (2.6 * x + 0.42)) + 0.006 * sin(t * (6.1 * x + 0.10)))
    }

    /// Middle ridge, between the far range and the near ridge.
    func midRidge(atUnit x: Double) -> CGFloat {
        let t = 2 * Double.pi
        return CGFloat(0.765 + 0.030 * sin(t * (1.4 * x + 0.85)) + 0.014 * sin(t * (3.3 * x + 0.20)))
    }

    func farRidge(atUnit x: Double) -> CGFloat {
        let t = 2 * Double.pi
        return CGFloat(0.715 + 0.045 * sin(t * (0.8 * x + 0.55)) + 0.020 * sin(t * (2.3 * x + 0.05)) + 0.008 * sin(t * (5.2 * x + 0.30)))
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
