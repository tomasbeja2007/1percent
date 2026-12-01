import SwiftUI

/// Finger-signature surface for the Personal Pact: a 2.4pt pearl stroke with
/// a soft 4pt glow, smoothed through quadratic curves, with the light 45ms
/// texture ticks while the finger moves.
struct SignatureCanvas: View {
    @Binding var strokes: [[CGPoint]]

    @State private var isDrawing = false

    var body: some View {
        SignaturePath(strokes: strokes)
            .stroke(OnePercentTheme.pearl, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            .shadow(color: .white.opacity(0.55), radius: 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !isDrawing {
                            isDrawing = true
                            strokes.append([value.startLocation])
                        }
                        strokes[strokes.count - 1].append(value.location)
                        HapticsEngine.shared.signatureTick()
                    }
                    .onEnded { _ in
                        isDrawing = false
                    }
            )
            .accessibilityLabel("Signature area. Draw your signature with one finger.")
    }

    /// Total drawn length in points, used to enable "Seal my 1% pact" past 40pt.
    static func length(of strokes: [[CGPoint]]) -> CGFloat {
        strokes.reduce(0) { total, stroke in
            zip(stroke, stroke.dropFirst()).reduce(total) { sum, pair in
                sum + hypot(pair.1.x - pair.0.x, pair.1.y - pair.0.y)
            }
        }
    }
}

/// Smooth strokes through the sampled points using quadratic curves between midpoints.
struct SignaturePath: Shape {
    let strokes: [[CGPoint]]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for points in strokes {
            guard let first = points.first else { continue }
            path.move(to: first)
            if points.count == 1 {
                path.addLine(to: first)
                continue
            }
            for index in 1..<points.count {
                let previous = points[index - 1]
                let current = points[index]
                let mid = CGPoint(x: (previous.x + current.x) / 2, y: (previous.y + current.y) / 2)
                path.addQuadCurve(to: mid, control: previous)
            }
            if let last = points.last { path.addLine(to: last) }
        }
        return path
    }
}
