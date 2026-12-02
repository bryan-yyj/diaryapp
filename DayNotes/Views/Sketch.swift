import SwiftUI

// MARK: - Palette (pencil on paper — nothing blue or purple)

enum Ink {
    static let paper = Color(red: 0.953, green: 0.925, blue: 0.863)
    static let paperDeep = Color(red: 0.925, green: 0.890, blue: 0.812)
    static let graphite = Color(red: 0.180, green: 0.170, blue: 0.157)
    static let pencil = Color(red: 0.420, green: 0.396, blue: 0.360)
    static let tomato = Color(red: 0.886, green: 0.333, blue: 0.247)
    static let marigold = Color(red: 0.949, green: 0.714, blue: 0.196)
    static let sage = Color(red: 0.561, green: 0.725, blue: 0.588)
    static let blush = Color(red: 0.957, green: 0.714, blue: 0.651)
}

// MARK: - Fonts

extension Font {
    static func hand(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("BradleyHandITCTT-Bold", size: size, relativeTo: style)
    }

    static func title(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom("Noteworthy-Bold", size: size, relativeTo: style)
    }
}

// MARK: - Seeded randomness so a drawing stays the same every redraw

struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64

    init(seed: Int) {
        state = UInt64(truncatingIfNeeded: seed) &+ 0x9E37_79B9_7F4A_7C15
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

// MARK: - Hand-drawn shapes

/// A rectangle drawn by a slightly shaky hand.
struct SketchRect: Shape {
    var seed: Int = 1
    var wobble: CGFloat = 2

    func path(in rect: CGRect) -> Path {
        var rng = SeededRNG(seed: seed)
        var points: [CGPoint] = []

        func jitter() -> CGFloat { CGFloat.random(in: -wobble...wobble, using: &rng) }
        func edge(_ a: CGPoint, _ b: CGPoint) {
            let length = hypot(b.x - a.x, b.y - a.y)
            let steps = max(1, Int(length / 36))
            for i in 0..<steps {
                let t = CGFloat(i) / CGFloat(steps)
                points.append(CGPoint(
                    x: a.x + (b.x - a.x) * t + jitter(),
                    y: a.y + (b.y - a.y) * t + jitter()
                ))
            }
        }

        let tl = CGPoint(x: rect.minX, y: rect.minY)
        let tr = CGPoint(x: rect.maxX, y: rect.minY)
        let br = CGPoint(x: rect.maxX, y: rect.maxY)
        let bl = CGPoint(x: rect.minX, y: rect.maxY)
        edge(tl, tr); edge(tr, br); edge(br, bl); edge(bl, tl)

        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
            CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        }

        var path = Path()
        let n = points.count
        path.move(to: mid(points[n - 1], points[0]))
        for i in 0..<n {
            path.addQuadCurve(to: mid(points[i], points[(i + 1) % n]), control: points[i])
        }
        path.closeSubpath()
        return path
    }
}

/// A circle scribbled in one go, overshooting where it started.
struct SketchCircle: Shape {
    var seed: Int = 1
    var wobble: CGFloat = 1.6

    func path(in rect: CGRect) -> Path {
        var rng = SeededRNG(seed: seed)
        var path = Path()
        let cx = rect.midX, cy = rect.midY
        let rx = rect.width / 2 - wobble, ry = rect.height / 2 - wobble
        let steps = 40
        let sweep = Double.pi * 2 + 0.55
        for i in 0...steps {
            let t = Double(i) / Double(steps)
            let angle = t * sweep - Double.pi / 2
            let grow = 1 + CGFloat(t) * 0.05
            let j = CGFloat.random(in: -wobble...wobble, using: &rng)
            let p = CGPoint(
                x: cx + (rx * grow + j) * CGFloat(cos(angle)),
                y: cy + (ry * grow + j) * CGFloat(sin(angle))
            )
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        return path
    }
}

/// A speech bubble: sketchy body with a little tail at the bottom left.
struct SketchBubble: Shape {
    var seed: Int = 1

    func path(in rect: CGRect) -> Path {
        let body = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height - 10)
        var path = SketchRect(seed: seed, wobble: 2.4).path(in: body)
        path.move(to: CGPoint(x: body.minX + 24, y: body.maxY - 1))
        path.addLine(to: CGPoint(x: body.minX + 14, y: rect.maxY))
        path.addLine(to: CGPoint(x: body.minX + 40, y: body.maxY - 1))
        return path
    }
}

/// A slightly wavering line, horizontal or vertical.
struct SketchLine: Shape {
    var seed: Int = 1
    var vertical = false

    func path(in rect: CGRect) -> Path {
        var rng = SeededRNG(seed: seed)
        var path = Path()
        let length = vertical ? rect.height : rect.width
        let steps = max(2, Int(length / 24))
        for i in 0...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let j = CGFloat.random(in: -1.2...1.2, using: &rng)
            let p = vertical
                ? CGPoint(x: rect.midX + j, y: rect.minY + length * t)
                : CGPoint(x: rect.minX + length * t, y: rect.midY + j)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        return path
    }
}

/// A wavy underline for titles.
struct Squiggle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let wave: CGFloat = 8
        var x = rect.minX
        path.move(to: CGPoint(x: x, y: rect.midY))
        var up = true
        while x < rect.maxX {
            let next = min(x + wave, rect.maxX)
            path.addQuadCurve(
                to: CGPoint(x: next, y: rect.midY),
                control: CGPoint(x: (x + next) / 2, y: rect.midY + (up ? -4 : 4))
            )
            x = next
            up.toggle()
        }
        return path
    }
}

// MARK: - Modifiers

struct SketchBox: ViewModifier {
    var seed: Int
    var fill: Color
    var line: Color = Ink.graphite

    func body(content: Content) -> some View {
        content.background {
            ZStack {
                SketchRect(seed: seed + 3).fill(Ink.graphite.opacity(0.12)).offset(x: 3, y: 4)
                SketchRect(seed: seed).fill(fill)
                SketchRect(seed: seed).stroke(line.opacity(0.85), lineWidth: 1.6)
                SketchRect(seed: seed + 7, wobble: 2.6).stroke(line.opacity(0.35), lineWidth: 1)
            }
            .accessibilityHidden(true)
        }
    }
}

extension View {
    func sketchBox(seed: Int = 1, fill: Color = Ink.paper, line: Color = Ink.graphite) -> some View {
        modifier(SketchBox(seed: seed, fill: fill, line: line))
    }
}

/// Plain handwritten word used as a button label. Padded to a 44pt target.
struct HandButton: View {
    let title: String
    var color: Color = Ink.graphite
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.hand(19))
                .foregroundStyle(color)
                .padding(.horizontal, 6)
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Paper

struct PaperBackground: View {
    var body: some View {
        ZStack {
            Ink.paper
            Canvas { context, size in
                var rng = SeededRNG(seed: 42)
                for _ in 0..<900 {
                    let x = CGFloat.random(in: 0...size.width, using: &rng)
                    let y = CGFloat.random(in: 0...size.height, using: &rng)
                    let a = Double.random(in: 0.02...0.08, using: &rng)
                    context.fill(
                        Path(ellipseIn: CGRect(x: x, y: y, width: 1.3, height: 1.3)),
                        with: .color(Ink.graphite.opacity(a))
                    )
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - Photo

/// Loads a journal photo from disk and fills its frame.
struct PhotoImage: View {
    let fileName: String
    var thumb = true
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Ink.paperDeep
            }
        }
        .task(id: fileName) {
            image = await PhotoStore.load(fileName, thumb: thumb)
        }
    }
}
