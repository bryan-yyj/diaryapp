import SwiftUI

/// The doodle under the calendar: a paper plane that looped a somersault across the page,
/// leaving a dotted trail, with a few stars around it. Purely decorative.
struct FlightDoodle: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                SomersaultTrail()
                    .stroke(Ink.pencil, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, dash: [3, 9]))

                StickerArt(assetID: "starter.plane")
                    .frame(width: 62, height: 62)
                    .position(x: w * 0.885, y: h * 0.215)

                star(Ink.marigold, seed: 181, size: 26).position(x: w * 0.10, y: h * 0.28)
                star(Ink.lavender, seed: 182, size: 17).position(x: w * 0.25, y: h * 0.12)
                star(Ink.blush, seed: 183, size: 22).position(x: w * 0.70, y: h * 0.84)
                star(Ink.marigold, seed: 184, size: 14).position(x: w * 0.94, y: h * 0.70)
                star(Ink.lavender, seed: 185, size: 20).position(x: w * 0.68, y: h * 0.16)

                Sparkle()
                    .stroke(Ink.lavenderDeep, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .frame(width: 15, height: 15)
                    .position(x: w * 0.24, y: h * 0.52)
            }
        }
        .frame(height: 150)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func star(_ color: Color, seed: Int, size: CGFloat) -> some View {
        ZStack {
            SketchStar(seed: seed).fill(color)
            SketchStar(seed: seed).stroke(Ink.graphite.opacity(0.75), style: StrokeStyle(lineWidth: 1.3, lineJoin: .round))
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(Double(seed % 5) * 9 - 18))
    }
}

/// Starts low on the left, loops once over itself, then climbs to the plane.
private struct SomersaultTrail: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        var path = Path()
        path.move(to: p(0.02, 0.72))
        path.addCurve(to: p(0.46, 0.76), control1: p(0.13, 1.00), control2: p(0.31, 0.96))
        path.addCurve(to: p(0.49, 0.20), control1: p(0.62, 0.55), control2: p(0.63, 0.22))
        path.addCurve(to: p(0.45, 0.74), control1: p(0.34, 0.18), control2: p(0.32, 0.60))
        path.addCurve(to: p(0.81, 0.30), control1: p(0.58, 0.90), control2: p(0.72, 0.52))
        return path
    }
}
