import SwiftUI

// MARK: - Palette (pencil on paper: muted, no blue, nothing bright)

struct Palette {
    let paper: Color
    let paperDeep: Color
    let graphite: Color
    let pencil: Color
    let tomato: Color
    let marigold: Color
    let sage: Color
    let blush: Color
    /// The soft wash used for bands, headers and pills (lavender in the first theme).
    let wash: Color
    /// A deeper shade of the wash for pencil lines: underlines, selection circles.
    let washDeep: Color
}

/// A color theme. Pick one in Settings. Every theme stays soft and paper-like.
enum Theme: String, CaseIterable, Identifiable {
    case paper, sage, dusk

    var id: String { rawValue }

    static let storageKey = "theme"

    /// The theme in use. `Ink` reads this; views rebuild when it changes.
    static var current: Theme = Theme(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .paper

    static func select(_ theme: Theme) {
        current = theme
        UserDefaults.standard.set(theme.rawValue, forKey: storageKey)
    }

    var name: String {
        switch self {
        case .paper: "Paper"
        case .sage: "Sage"
        case .dusk: "Dusk"
        }
    }

    var blurb: String {
        switch self {
        case .paper: "Warm cream and soft lavender."
        case .sage: "Pale green paper, quiet and fresh."
        case .dusk: "Dim, cozy paper for late nights."
        }
    }

    var palette: Palette {
        switch self {
        case .paper:
            return Palette(
                paper: Color(red: 0.953, green: 0.925, blue: 0.863),
                paperDeep: Color(red: 0.925, green: 0.890, blue: 0.812),
                graphite: Color(red: 0.180, green: 0.170, blue: 0.157),
                pencil: Color(red: 0.420, green: 0.396, blue: 0.360),
                tomato: Color(red: 0.886, green: 0.333, blue: 0.247),
                marigold: Color(red: 0.949, green: 0.714, blue: 0.196),
                sage: Color(red: 0.561, green: 0.725, blue: 0.588),
                blush: Color(red: 0.957, green: 0.714, blue: 0.651),
                wash: Color(red: 0.800, green: 0.760, blue: 0.900),
                washDeep: Color(red: 0.560, green: 0.510, blue: 0.740)
            )
        case .sage:
            return Palette(
                paper: Color(red: 0.894, green: 0.906, blue: 0.827),
                paperDeep: Color(red: 0.835, green: 0.855, blue: 0.769),
                graphite: Color(red: 0.157, green: 0.188, blue: 0.165),
                pencil: Color(red: 0.337, green: 0.388, blue: 0.349),
                tomato: Color(red: 0.769, green: 0.416, blue: 0.329),
                marigold: Color(red: 0.827, green: 0.682, blue: 0.357),
                sage: Color(red: 0.490, green: 0.620, blue: 0.510),
                blush: Color(red: 0.835, green: 0.682, blue: 0.620),
                wash: Color(red: 0.690, green: 0.776, blue: 0.671),
                washDeep: Color(red: 0.396, green: 0.529, blue: 0.420)
            )
        case .dusk:
            return Palette(
                paper: Color(red: 0.808, green: 0.757, blue: 0.686),
                paperDeep: Color(red: 0.745, green: 0.690, blue: 0.620),
                graphite: Color(red: 0.188, green: 0.153, blue: 0.141),
                pencil: Color(red: 0.333, green: 0.282, blue: 0.259),
                tomato: Color(red: 0.690, green: 0.349, blue: 0.286),
                marigold: Color(red: 0.769, green: 0.580, blue: 0.282),
                sage: Color(red: 0.494, green: 0.580, blue: 0.486),
                blush: Color(red: 0.780, green: 0.569, blue: 0.510),
                wash: Color(red: 0.667, green: 0.600, blue: 0.690),
                washDeep: Color(red: 0.443, green: 0.376, blue: 0.490)
            )
        }
    }
}

/// The colors the app draws with. They follow the current `Theme`.
/// `lavender` and `lavenderDeep` are the wash colors; they keep their names from the mockups.
enum Ink {
    static var paper: Color { Theme.current.palette.paper }
    static var paperDeep: Color { Theme.current.palette.paperDeep }
    static var graphite: Color { Theme.current.palette.graphite }
    static var pencil: Color { Theme.current.palette.pencil }
    static var tomato: Color { Theme.current.palette.tomato }
    static var marigold: Color { Theme.current.palette.marigold }
    static var sage: Color { Theme.current.palette.sage }
    static var blush: Color { Theme.current.palette.blush }
    static var lavender: Color { Theme.current.palette.wash }
    static var lavenderDeep: Color { Theme.current.palette.washDeep }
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

/// A speech bubble: sketchy body with a little tail at the bottom left (or right).
struct SketchBubble: Shape {
    var seed: Int = 1
    var tailRight = false

    func path(in rect: CGRect) -> Path {
        let body = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height - 10)
        var path = SketchRect(seed: seed, wobble: 2.4).path(in: body)
        if tailRight {
            path.move(to: CGPoint(x: body.maxX - 24, y: body.maxY - 1))
            path.addLine(to: CGPoint(x: body.maxX - 14, y: rect.maxY))
            path.addLine(to: CGPoint(x: body.maxX - 40, y: body.maxY - 1))
        } else {
            path.move(to: CGPoint(x: body.minX + 24, y: body.maxY - 1))
            path.addLine(to: CGPoint(x: body.minX + 14, y: rect.maxY))
            path.addLine(to: CGPoint(x: body.minX + 40, y: body.maxY - 1))
        }
        return path
    }
}

/// A five-point star scribbled with a shaky hand.
struct SketchStar: Shape {
    var seed: Int = 1

    func path(in rect: CGRect) -> Path {
        var rng = SeededRNG(seed: seed)
        var path = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        for i in 0..<10 {
            let base = i % 2 == 0 ? radius : radius * 0.45
            let r = base + CGFloat.random(in: -radius * 0.07...radius * 0.07, using: &rng)
            let a = Double(i) * Double.pi / 5 - Double.pi / 2
            let p = CGPoint(x: c.x + r * CGFloat(cos(a)), y: c.y + r * CGFloat(sin(a)))
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }
}

/// Three little ticks, like a doodle saying "ta-da".
struct Sparkle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let c = CGPoint(x: rect.midX, y: rect.maxY)
        let radius = min(rect.width, rect.height)
        for angle in [-70.0, -35.0, 0.0] {
            let a = angle * Double.pi / 180 - Double.pi / 2 + Double.pi / 4
            let from = CGPoint(x: c.x + radius * 0.55 * CGFloat(cos(a)), y: c.y + radius * 0.55 * CGFloat(sin(a)))
            let to = CGPoint(x: c.x + radius * CGFloat(cos(a)), y: c.y + radius * CGFloat(sin(a)))
            path.move(to: from); path.addLine(to: to)
        }
        return path
    }
}

/// A watercolor-ish wash: a soft, slightly uneven pill that sits behind text.
struct Wash: Shape {
    var seed: Int = 1

    func path(in rect: CGRect) -> Path {
        var rng = SeededRNG(seed: seed)
        let count = 56
        var points: [CGPoint] = []
        for i in 0..<count {
            let a = Double(i) / Double(count) * Double.pi * 2
            let ca = CGFloat(cos(a)), sa = CGFloat(sin(a))
            // A superellipse is a pill-ish rectangle with soft corners.
            let x = (ca < 0 ? -1 : 1) * pow(abs(ca), 0.35)
            let y = (sa < 0 ? -1 : 1) * pow(abs(sa), 0.35)
            let jx = CGFloat.random(in: -2...2, using: &rng)
            let jy = CGFloat.random(in: -1.6...1.6, using: &rng)
            points.append(CGPoint(
                x: rect.midX + x * rect.width / 2 + jx,
                y: rect.midY + y * rect.height / 2 + jy
            ))
        }
        var path = Path()
        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
            CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        }
        path.move(to: mid(points[count - 1], points[0]))
        for i in 0..<count {
            path.addQuadCurve(to: mid(points[i], points[(i + 1) % count]), control: points[i])
        }
        path.closeSubpath()
        return path
    }
}

/// A single brush swoosh for under titles.
struct Swoosh: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.7))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.25),
            control: CGPoint(x: rect.midX, y: rect.maxY + rect.height * 0.2)
        )
        return path
    }
}

/// A small chevron, drawn by hand; points up.
struct Chevron: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX + 0.5, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 1))
        return path
    }
}

/// A strip of washi tape holding a photo to the page.
struct Tape: View {
    var seed = 1
    var color: Color = Ink.lavender
    var angle: Double = -5

    var body: some View {
        ZStack {
            SketchRect(seed: seed, wobble: 1.2).fill(color.opacity(0.6))
            SketchRect(seed: seed, wobble: 1.2).stroke(Ink.graphite.opacity(0.35), lineWidth: 1)
        }
        .frame(width: 64, height: 22)
        .rotationEffect(.degrees(angle))
        .accessibilityHidden(true)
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
                // Crumpled-paper creases: a dark fold with a pale edge beside it.
                var creaseRNG = SeededRNG(seed: 7)
                for _ in 0..<11 {
                    var x = CGFloat.random(in: 0...size.width, using: &creaseRNG)
                    var y = CGFloat.random(in: 0...size.height, using: &creaseRNG)
                    var crease = Path()
                    crease.move(to: CGPoint(x: x, y: y))
                    let heading = Double.random(in: 0...(Double.pi * 2), using: &creaseRNG)
                    for _ in 0..<4 {
                        let turn = Double.random(in: -0.7...0.7, using: &creaseRNG)
                        let len = CGFloat.random(in: 40...120, using: &creaseRNG)
                        x += len * CGFloat(cos(heading + turn))
                        y += len * CGFloat(sin(heading + turn))
                        crease.addLine(to: CGPoint(x: x, y: y))
                    }
                    context.stroke(crease, with: .color(Ink.graphite.opacity(0.05)), lineWidth: 1.2)
                    context.stroke(
                        crease.offsetBy(dx: 1.5, dy: 1.5),
                        with: .color(Ink.marigold.opacity(0.06)),
                        lineWidth: 1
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
