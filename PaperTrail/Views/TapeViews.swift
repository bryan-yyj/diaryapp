import SwiftUI

/// Washi tape drawing. A strip is the design's tile repeated along its length at one fixed
/// scale, so stars and checks never stretch, however long the strip.
enum TapeArt {
    /// Every strip is this wide (points), whatever its length.
    static let width: CGFloat = 26

    private static let cache = NSCache<NSString, UIImage>()

    static func tile(_ assetID: String) -> UIImage? {
        if let cached = cache.object(forKey: assetID as NSString) { return cached }
        guard let url = Bundle.main.url(forResource: assetID, withExtension: "png"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: assetID as NSString)
        return image
    }

    /// How much the tile is scaled so exactly one tile fits the strip's width. Never depends on length.
    static func patternScale(_ tile: UIImage) -> CGFloat { width / max(tile.size.height, 1) }
}

/// One horizontal strip, `length` long, with torn ends. Rotate and position it from outside.
struct TapeStripView: View {
    let assetID: String
    let length: CGFloat

    var body: some View {
        Group {
            if let tile = TapeArt.tile(assetID) {
                // Tiles start at the strip's first end, so lengthening never slides the pattern.
                TornStrip().fill(ImagePaint(image: Image(uiImage: tile), scale: TapeArt.patternScale(tile)))
            } else {
                TornStrip().fill(Ink.lavender.opacity(0.8))
            }
        }
        .frame(width: max(length, 1), height: TapeArt.width)
        .opacity(0.94)
    }
}

/// A rectangle with zigzag, hand-torn ends.
private struct TornStrip: Shape {
    func path(in rect: CGRect) -> Path {
        let teeth = 4
        let depth = min(3, rect.width / 6)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        for i in 1...teeth {
            let y = rect.minY + rect.height * CGFloat(i) / CGFloat(teeth)
            let x = rect.maxX - (i % 2 == 1 ? depth : 0)
            p.addLine(to: CGPoint(x: x, y: y))
        }
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        for i in 1...teeth {
            let y = rect.maxY - rect.height * CGFloat(i) / CGFloat(teeth)
            let x = rect.minX + (i % 2 == 1 ? depth : 0)
            p.addLine(to: CGPoint(x: x, y: y))
        }
        p.closeSubpath()
        return p
    }
}

/// A strip following a line: the tile is laid along the curve piece by piece, so the pattern
/// keeps one scale and bends with the tape.
struct CurvedTape: View {
    let assetID: String
    /// The center line, in this view's coordinates.
    let points: [CGPoint]

    var body: some View {
        Canvas { context, _ in
            let line = TapePath.resample(points, step: 4)
            guard line.count > 1 else { return }
            let half = TapeArt.width / 2
            let sides: [(CGPoint, CGPoint)] = line.indices.map { i in
                let a = line[max(i - 1, 0)], b = line[min(i + 1, line.count - 1)]
                let d = max(TapePath.distance(a, b), 0.001)
                let nx = -(b.y - a.y) / d * half, ny = (b.x - a.x) / d * half
                return (CGPoint(x: line[i].x + nx, y: line[i].y + ny), CGPoint(x: line[i].x - nx, y: line[i].y - ny))
            }

            var outline = Path()
            outline.move(to: sides[0].0)
            for s in sides.dropFirst() { outline.addLine(to: s.0) }
            tear(&outline, from: sides[sides.count - 1].0, to: sides[sides.count - 1].1,
                 inward: direction(line[line.count - 1], line[line.count - 2]))
            for s in sides.reversed().dropFirst() { outline.addLine(to: s.1) }
            tear(&outline, from: sides[0].1, to: sides[0].0, inward: direction(line[0], line[1]))
            outline.closeSubpath()

            let tile = TapeArt.tile(assetID)
            context.opacity = 0.94
            context.drawLayer { layer in
                layer.clip(to: outline)
                guard let tile else {
                    layer.fill(outline, with: .color(Ink.lavender))
                    return
                }
                var along: CGFloat = 0
                for i in 0..<(line.count - 1) {
                    let a = line[i], b = line[i + 1]
                    let length = TapePath.distance(a, b)
                    let t = direction(a, b)
                    var quad = Path()
                    quad.move(to: CGPoint(x: sides[i].0.x - t.dx * 0.6, y: sides[i].0.y - t.dy * 0.6))
                    quad.addLine(to: CGPoint(x: sides[i + 1].0.x + t.dx * 0.6, y: sides[i + 1].0.y + t.dy * 0.6))
                    quad.addLine(to: CGPoint(x: sides[i + 1].1.x + t.dx * 0.6, y: sides[i + 1].1.y + t.dy * 0.6))
                    quad.addLine(to: CGPoint(x: sides[i].1.x - t.dx * 0.6, y: sides[i].1.y - t.dy * 0.6))
                    quad.closeSubpath()
                    var piece = layer
                    piece.clip(to: quad)
                    piece.translateBy(x: a.x, y: a.y)
                    piece.rotate(by: .radians(Double(atan2(b.y - a.y, b.x - a.x))))
                    // Replace rather than blend, so overlapping pieces never darken into seams.
                    piece.blendMode = .copy
                    piece.fill(Path(CGRect(x: -half, y: -TapeArt.width, width: length + TapeArt.width, height: TapeArt.width * 2)),
                               with: .tiledImage(Image(uiImage: tile), origin: CGPoint(x: -along, y: -half),
                                                 scale: TapeArt.patternScale(tile)))
                    along += length
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func direction(_ a: CGPoint, _ b: CGPoint) -> CGVector {
        let d = max(TapePath.distance(a, b), 0.001)
        return CGVector(dx: (b.x - a.x) / d, dy: (b.y - a.y) / d)
    }

    /// A zigzag, hand-torn end.
    private func tear(_ path: inout Path, from a: CGPoint, to b: CGPoint, inward: CGVector) {
        for i in 1...4 {
            let f = CGFloat(i) / 4
            let depth: CGFloat = i % 2 == 1 ? 3 : 0
            path.addLine(to: CGPoint(x: a.x + (b.x - a.x) * f + inward.dx * depth, y: a.y + (b.y - a.y) * f + inward.dy * depth))
        }
    }
}

/// A short preview of a design, for the tray and the shop.
struct TapeSwatch: View {
    let assetID: String
    var length: CGFloat = 92

    var body: some View {
        TapeStripView(assetID: assetID, length: length)
            .rotationEffect(.degrees(-4))
            .frame(width: length + 8, height: TapeArt.width + 10)
            .accessibilityHidden(true)
    }
}

/// The tape layer over a diary page, under the stickers.
/// While drawing, a finger's trail becomes a strip, and it can start anywhere, even on top of
/// other tape: placed strips never take touches. Undo is the way to take one back.
struct TapeLayer: View {
    let tapes: [PlacedTape]
    /// The design being drawn with, while in tape drawing mode.
    var placing: String?
    var onAdd: ((PlacedTape) -> Void)?

    static let space = "diaryCanvas"

    /// The finger's trail while a new strip is being drawn.
    @State private var trail: [CGPoint] = []
    @GestureState private var drawing = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let maxY = Double(geo.size.height / max(w, 1))
            ZStack(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    ForEach(tapes.sorted { $0.order < $1.order }) { tape in
                        strip(tape, width: w)
                    }
                    if let placing, trail.count > 1 {
                        CurvedTape(assetID: placing, points: trail)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                .clipped()
                .allowsHitTesting(false)

                if let placing {
                    // Catches the stroke. Only exists in drawing mode.
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(drawGesture(placing, width: w, maxY: maxY))
                        .accessibilityHidden(true)
                }
            }
        }
        .coordinateSpace(name: Self.space)
        .allowsHitTesting(placing != nil)
        // A cancelled drag leaves no preview behind.
        .onChange(of: drawing) { _, active in if !active { trail = [] } }
    }

    private func strip(_ tape: PlacedTape, width: CGFloat) -> some View {
        let points = tape.screenPoints(width: width)
        let xs = points.map(\.x), ys = points.map(\.y)
        let pad = TapeArt.width / 2 + 2
        let box = CGRect(x: (xs.min() ?? 0) - pad, y: (ys.min() ?? 0) - pad,
                         width: (xs.max() ?? 0) - (xs.min() ?? 0) + pad * 2,
                         height: (ys.max() ?? 0) - (ys.min() ?? 0) + pad * 2)
        let local = points.map { CGPoint(x: $0.x - box.minX, y: $0.y - box.minY) }
        return CurvedTape(assetID: tape.assetID, points: local)
            .frame(width: box.width, height: box.height)
            .accessibilityElement()
            .accessibilityLabel(StickerCatalog.tape(tape.assetID)?.name ?? "Washi tape")
            .accessibilityIdentifier("tape-\(tape.id.uuidString)")
            .position(x: box.midX, y: box.midY)
    }

    private func drawGesture(_ assetID: String, width: CGFloat, maxY: Double) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .updating($drawing) { _, state, _ in state = true }
            .onChanged { value in
                if trail.isEmpty { trail = [value.startLocation] }
                trail = TapePath.extend(trail, with: value.location)
            }
            .onEnded { value in
                let finished = TapePath.extend(trail.isEmpty ? [value.startLocation] : trail, with: value.location)
                trail = []
                // A tap or a tiny drag makes nothing; a cancelled drag never gets here.
                let next = (tapes.map(\.order).max() ?? -1) + 1
                if let tape = TapePlacements.makeStrip(assetID, trail: finished, pageWidth: width, maxY: maxY, order: next) {
                    onAdd?(tape)
                }
            }
    }
}

/// Shown instead of the sticker collection while drawing tape.
struct TapeBar: View {
    let placing: String?
    let canUndo: Bool
    let onUndo: () -> Void
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SketchLine(seed: 9).stroke(Ink.graphite.opacity(0.7), lineWidth: 1.5).frame(height: 4)
            HStack(spacing: 10) {
                if let placing { TapeSwatch(assetID: placing, length: 56) }
                Text("Draw on your page to stick it.")
                    .font(.hand(17))
                    .foregroundStyle(Ink.graphite)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
            }
            .padding(.horizontal, 16)
            HStack(spacing: 6) {
                HandButton(title: "Undo", color: canUndo ? Ink.graphite : Ink.pencil, action: onUndo)
                    .disabled(!canUndo)
                Spacer()
                HandButton(title: "Done", action: onDone)
                    .tourSpot(.tapeDone)
            }
            .padding(.horizontal, 16)
        }
        .padding(.bottom, 4)
        .background(Ink.paperDeep.opacity(0.6))
    }
}
