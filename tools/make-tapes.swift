// Generates the bundled washi tape tiles: seamless, transparent-edged PNGs, one per design.
// Each tile is exactly one tape width tall (52 px = 26 pt at the app's 0.5 pattern scale) and
// repeats left to right. Run from the repo root: swift tools/make-tapes.swift
import AppKit

let H = 52
let out = "PaperTrail/Resources/Tapes"

func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor {
    CGColor(srgbRed: r, green: g, blue: b, alpha: a)
}

func tile(_ name: String, width: Int = H, base: CGColor, draw: (CGContext, Int) -> Void) {
    let ctx = CGContext(data: nil, width: width, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(base)
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: H))
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    draw(ctx, width)
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/tape.\(name).png"))
    print("tape.\(name).png \(width)x\(H)")
}

func star(_ c: CGContext, _ cx: Double, _ cy: Double, _ r: Double) {
    for i in 0..<10 {
        let rr = i % 2 == 0 ? r : r * 0.45
        let a = Double(i) * .pi / 5 - .pi / 2
        let p = CGPoint(x: cx + rr * cos(a), y: cy - rr * sin(a))
        i == 0 ? c.move(to: p) : c.addLine(to: p)
    }
    c.closePath()
}

func heart(_ c: CGContext, _ cx: Double, _ cy: Double, _ s: Double) {
    c.move(to: CGPoint(x: cx, y: cy - s * 0.9))
    c.addCurve(to: CGPoint(x: cx - s, y: cy + s * 0.2), control1: CGPoint(x: cx - s * 0.5, y: cy - s * 0.45), control2: CGPoint(x: cx - s, y: cy - s * 0.3))
    c.addCurve(to: CGPoint(x: cx, y: cy + s * 0.35), control1: CGPoint(x: cx - s, y: cy + s * 0.75), control2: CGPoint(x: cx - s * 0.2, y: cy + s * 0.8))
    c.addCurve(to: CGPoint(x: cx + s, y: cy + s * 0.2), control1: CGPoint(x: cx + s * 0.2, y: cy + s * 0.8), control2: CGPoint(x: cx + s, y: cy + s * 0.75))
    c.addCurve(to: CGPoint(x: cx, y: cy - s * 0.9), control1: CGPoint(x: cx + s, y: cy - s * 0.3), control2: CGPoint(x: cx + s * 0.5, y: cy - s * 0.45))
    c.closePath()
}

func dot(_ c: CGContext, _ x: Double, _ y: Double, _ r: Double) { c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }

// Starter (free)
tile("starter.stars", width: 52, base: rgb(0.87, 0.83, 0.93, 0.9)) { c, _ in
    c.setFillColor(rgb(0.95, 0.72, 0.22)); star(c, 15, 26, 10); c.fillPath()
    c.setFillColor(rgb(0.98, 0.95, 0.88)); c.fillEllipse(in: CGRect(x: 38, y: 12, width: 5, height: 5))
    c.fillEllipse(in: CGRect(x: 40, y: 36, width: 4, height: 4))
}
tile("starter.checks", width: 52, base: rgb(0.98, 0.95, 0.89, 0.9)) { c, _ in
    c.setFillColor(rgb(0.93, 0.67, 0.64, 0.9))
    for x in 0..<4 { for y in 0..<4 where (x + y) % 2 == 0 { c.fill(CGRect(x: x * 13, y: y * 13, width: 13, height: 13)) } }
}
tile("starter.stripes", width: 52, base: rgb(0.97, 0.95, 0.88, 0.9)) { c, w in
    c.setStrokeColor(rgb(0.62, 0.74, 0.58, 0.95)); c.setLineWidth(5)
    for k in -8...8 { let o = Double(k * 13); c.move(to: CGPoint(x: o, y: 0)); c.addLine(to: CGPoint(x: o + 52, y: 52)) }
    c.strokePath()
}
// Goose behaviour
tile("goose.dots", width: 52, base: rgb(0.99, 0.97, 0.92, 0.92)) { c, _ in
    c.setFillColor(rgb(0.96, 0.6, 0.26))
    c.fillEllipse(in: CGRect(x: 7, y: 7, width: 12, height: 12))
    c.fillEllipse(in: CGRect(x: 33, y: 33, width: 12, height: 12))
    c.setFillColor(rgb(0.36, 0.33, 0.3))
    c.fillEllipse(in: CGRect(x: 36, y: 10, width: 5, height: 5))
    c.fillEllipse(in: CGRect(x: 10, y: 36, width: 5, height: 5))
}
// Cozy shops
tile("cozy-shops.gingham", width: 52, base: rgb(0.97, 0.95, 0.88, 0.92)) { c, _ in
    c.setFillColor(rgb(0.42, 0.6, 0.45, 0.42))
    for i in 0..<2 { c.fill(CGRect(x: i * 26, y: 0, width: 13, height: 52)); c.fill(CGRect(x: 0, y: i * 26, width: 52, height: 13)) }
}
// Oreo doodle
tile("oreo-doodle.hearts", width: 52, base: rgb(0.98, 0.86, 0.86, 0.9)) { c, _ in
    c.setStrokeColor(rgb(0.8, 0.3, 0.33)); c.setLineWidth(3)
    heart(c, 15, 27, 9); c.strokePath()
    c.setFillColor(rgb(0.8, 0.3, 0.33)); heart(c, 40, 24, 5); c.fillPath()
}
// Desk daydreams
tile("desk-daydreams.grid", width: 52, base: rgb(0.99, 0.98, 0.94, 0.92)) { c, _ in
    c.setStrokeColor(rgb(0.55, 0.68, 0.78, 0.7)); c.setLineWidth(1.5)
    for i in 0..<4 { let v = Double(i * 13) + 0.75
        c.move(to: CGPoint(x: v, y: 0)); c.addLine(to: CGPoint(x: v, y: 52))
        c.move(to: CGPoint(x: 0, y: v)); c.addLine(to: CGPoint(x: 52, y: v)) }
    c.strokePath()
}
// Super cute cafe
tile("super-cute-cafe.sprinkles", width: 52, base: rgb(0.99, 0.84, 0.87, 0.92)) { c, _ in
    let bits: [(Double, Double, Double, CGColor)] = [
        (10, 12, 0.6, rgb(0.98, 0.98, 0.95)), (30, 9, -0.5, rgb(0.55, 0.78, 0.9)), (44, 22, 1.2, rgb(0.97, 0.82, 0.35)),
        (16, 31, -1.1, rgb(0.6, 0.84, 0.6)), (35, 40, 0.3, rgb(0.98, 0.98, 0.95)), (9, 44, 1.0, rgb(0.78, 0.6, 0.9)),
        (25, 22, 0.1, rgb(0.97, 0.5, 0.5))]
    c.setLineWidth(3.6)
    for (x, y, a, col) in bits {
        c.setStrokeColor(col)
        c.move(to: CGPoint(x: x - 4 * cos(a), y: y - 4 * sin(a))); c.addLine(to: CGPoint(x: x + 4 * cos(a), y: y + 4 * sin(a)))
        c.strokePath()
    }
}

// MARK: - Second and third designs (three per S$2.99-tier pack, two for the S$1.99 pack)

// Goose behaviour: little webbed footprints walking along.
tile("goose.footprints", width: 52, base: rgb(0.84, 0.89, 0.82, 0.92)) { c, _ in
    c.setFillColor(rgb(0.9, 0.52, 0.22))
    for (x, y) in [(13.0, 34.0), (39.0, 18.0)] {
        // Heel at the back, three toes with rounded tips, and webbing that dips between them.
        c.move(to: CGPoint(x: x - 8, y: y))
        c.addLine(to: CGPoint(x: x + 6, y: y + 8))
        c.addQuadCurve(to: CGPoint(x: x + 9, y: y), control: CGPoint(x: x + 2, y: y + 4))
        c.addQuadCurve(to: CGPoint(x: x + 6, y: y - 8), control: CGPoint(x: x + 2, y: y - 4))
        c.closePath(); c.fillPath()
        for (tx, ty) in [(6.0, 8.0), (9.0, 0.0), (6.0, -8.0)] { dot(c, x + tx, y + ty, 2.3) }
        dot(c, x - 8, y, 2)
    }
}
// Cozy shops: a shop awning, and leaf sprigs on kraft paper.
tile("cozy-shops.awning", width: 52, base: rgb(0.97, 0.94, 0.86, 0.94)) { c, _ in
    c.setFillColor(rgb(0.73, 0.35, 0.3, 0.92))
    for x in [0.0, 26.0] { c.fill(CGRect(x: x, y: 12, width: 13, height: 40)); c.fillEllipse(in: CGRect(x: x, y: 5.5, width: 13, height: 13)) }
}
tile("cozy-shops.sprigs", width: 52, base: rgb(0.8, 0.68, 0.52, 0.92)) { c, _ in
    c.setStrokeColor(rgb(0.24, 0.36, 0.25)); c.setLineWidth(2)
    c.move(to: CGPoint(x: 6, y: 20)); c.addQuadCurve(to: CGPoint(x: 38, y: 32), control: CGPoint(x: 22, y: 20)); c.strokePath()
    c.setFillColor(rgb(0.33, 0.47, 0.32))
    for (x, y, a) in [(14.0, 28.0, 0.7), (22.0, 17.0, -0.6), (29.0, 36.0, 0.9), (34.0, 24.0, -0.3), (41.0, 34.0, 0.2)] {
        c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: a); c.fillEllipse(in: CGRect(x: -6, y: -3, width: 12, height: 6)); c.restoreGState()
    }
    c.setFillColor(rgb(0.97, 0.93, 0.85)); dot(c, 46, 12, 2.5); dot(c, 11, 42, 2)
}
// Oreo doodle: a night sky, and daisies.
tile("oreo-doodle.night", width: 52, base: rgb(0.3, 0.28, 0.29, 0.93)) { c, _ in
    c.setFillColor(rgb(0.96, 0.8, 0.4)); star(c, 14, 31, 8); c.fillPath()
    c.setStrokeColor(rgb(0.95, 0.92, 0.85)); c.setLineWidth(2.5)
    c.addArc(center: CGPoint(x: 38, y: 24), radius: 8, startAngle: 1.0, endAngle: 5.0, clockwise: false); c.strokePath()
    c.setFillColor(rgb(0.95, 0.92, 0.85)); dot(c, 27, 12, 1.6); dot(c, 45, 42, 2); dot(c, 6, 10, 1.4)
}
tile("oreo-doodle.daisies", width: 52, base: rgb(0.76, 0.82, 0.68, 0.92)) { c, _ in
    for (x, y, r) in [(15.0, 30.0, 6.0), (39.0, 18.0, 4.5), (40.0, 41.0, 3.0)] {
        c.setFillColor(rgb(0.99, 0.97, 0.92))
        for i in 0..<6 { let a = Double(i) * .pi / 3; dot(c, x + r * cos(a), y + r * sin(a), r * 0.62) }
        c.setFillColor(rgb(0.93, 0.68, 0.22)); dot(c, x, y, r * 0.55)
    }
}
// Desk daydreams: lined note paper, and paper confetti.
tile("desk-daydreams.notes", width: 52, base: rgb(0.98, 0.9, 0.58, 0.93)) { c, _ in
    c.setStrokeColor(rgb(0.4, 0.52, 0.62, 0.65)); c.setLineWidth(1.5)
    for y in [13.0, 26.0, 39.0] { c.move(to: CGPoint(x: 0, y: y)); c.addLine(to: CGPoint(x: 52, y: y)) }
    c.strokePath()
    c.setStrokeColor(rgb(0.85, 0.35, 0.3, 0.8)); c.move(to: CGPoint(x: 9, y: 0)); c.addLine(to: CGPoint(x: 9, y: 52)); c.strokePath()
}
tile("desk-daydreams.confetti", width: 52, base: rgb(0.97, 0.95, 0.9, 0.93)) { c, _ in
    let colors = [rgb(0.93, 0.52, 0.45), rgb(0.55, 0.74, 0.62), rgb(0.64, 0.57, 0.82), rgb(0.96, 0.78, 0.35)]
    for (i, p) in [(9.0, 13.0), (27.0, 31.0), (44.0, 11.0), (13.0, 40.0), (40.0, 42.0), (26.0, 8.0)].enumerated() {
        c.setFillColor(colors[i % 4])
        if i % 2 == 0 { c.move(to: CGPoint(x: p.0 - 5, y: p.1 - 4)); c.addLine(to: CGPoint(x: p.0 + 5, y: p.1 - 2)); c.addLine(to: CGPoint(x: p.0 - 1, y: p.1 + 6)); c.closePath(); c.fillPath() }
        else { dot(c, p.0, p.1, 4) }
    }
}
// Super cute cafe: cherries, and chocolate drizzle.
tile("super-cute-cafe.cherries", width: 52, base: rgb(0.82, 0.92, 0.84, 0.92)) { c, _ in
    c.setStrokeColor(rgb(0.35, 0.52, 0.3)); c.setLineWidth(2)
    c.move(to: CGPoint(x: 20, y: 40)); c.addQuadCurve(to: CGPoint(x: 15, y: 22), control: CGPoint(x: 13, y: 32))
    c.move(to: CGPoint(x: 20, y: 40)); c.addQuadCurve(to: CGPoint(x: 32, y: 23), control: CGPoint(x: 30, y: 34)); c.strokePath()
    c.setFillColor(rgb(0.82, 0.25, 0.3)); dot(c, 15, 18, 7); dot(c, 32, 19, 7)
    c.setFillColor(rgb(1, 0.85, 0.85)); dot(c, 13, 20, 1.8); dot(c, 30, 21, 1.8)
    c.setFillColor(rgb(0.99, 0.97, 0.93)); dot(c, 45, 38, 2.5); dot(c, 44, 9, 1.8)
}
tile("super-cute-cafe.drizzle", width: 52, base: rgb(0.97, 0.88, 0.7, 0.93)) { c, _ in
    c.setStrokeColor(rgb(0.45, 0.28, 0.18)); c.setLineWidth(6)
    for y in [16.0, 37.0] {
        c.move(to: CGPoint(x: -13, y: y))
        for x in stride(from: -13.0, to: 65.0, by: 26.0) {
            c.addQuadCurve(to: CGPoint(x: x + 13, y: y), control: CGPoint(x: x + 6.5, y: y + 9))
            c.addQuadCurve(to: CGPoint(x: x + 26, y: y), control: CGPoint(x: x + 19.5, y: y - 9))
        }
        c.strokePath()
    }
}
