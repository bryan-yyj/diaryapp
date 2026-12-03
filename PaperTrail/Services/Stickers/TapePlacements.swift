import CoreGraphics
import Foundation
import SwiftData

/// A point of a strip, in page widths from the page's top-left.
struct TapePoint: Codable, Equatable {
    var x: Double
    var y: Double
}

/// A strip of tape while the page is being decorated: a line through `points` (at least two).
struct PlacedTape: Identifiable, Equatable, Codable {
    var id = UUID()
    var assetID: String
    var points: [TapePoint]
    var order: Int

    init(id: UUID = UUID(), assetID: String, points: [TapePoint], order: Int) {
        self.id = id
        self.assetID = assetID
        self.points = points
        self.order = order
    }

    /// A straight strip.
    init(id: UUID = UUID(), assetID: String, startX: Double, startY: Double, endX: Double, endY: Double, order: Int) {
        self.init(id: id, assetID: assetID, points: [TapePoint(x: startX, y: startY), TapePoint(x: endX, y: endY)], order: order)
    }

    var startX: Double { points.first?.x ?? 0 }
    var startY: Double { points.first?.y ?? 0 }
    var endX: Double { points.last?.x ?? 0 }
    var endY: Double { points.last?.y ?? 0 }

    func screenPoints(width: CGFloat) -> [CGPoint] { points.map { CGPoint(x: $0.x * width, y: $0.y * width) } }
    func start(width: CGFloat) -> CGPoint { CGPoint(x: startX * width, y: startY * width) }
    func end(width: CGFloat) -> CGPoint { CGPoint(x: endX * width, y: endY * width) }
}

enum TapeGeometry {
    /// Shorter gestures (or taps) don't make a strip.
    static let minLength: CGFloat = 12

    /// Length, angle and middle of the straight line between two points.
    static func metrics(_ a: CGPoint, _ b: CGPoint) -> (length: CGFloat, angle: Double, center: CGPoint) {
        let dx = b.x - a.x, dy = b.y - a.y
        return (hypot(dx, dy), Double(atan2(dy, dx)), CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2))
    }
}

/// Turning a finger's trail into a strip of tape.
enum TapePath {
    /// Samples closer than this to the last one are ignored, so jitter doesn't kink the tape.
    static let spacing: CGFloat = 3
    /// A trail that never strays further than this from a straight line becomes a straight strip.
    static let straightness: CGFloat = 7

    static func length(_ points: [CGPoint]) -> CGFloat {
        zip(points, points.dropFirst()).reduce(0) { $0 + distance($1.0, $1.1) }
    }

    static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(b.x - a.x, b.y - a.y) }

    private static func distance(_ p: CGPoint, toSegment a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x, dy = b.y - a.y
        let l2 = dx * dx + dy * dy
        guard l2 > 0 else { return distance(p, a) }
        let t = min(1, max(0, ((p.x - a.x) * dx + (p.y - a.y) * dy) / l2))
        return distance(p, CGPoint(x: a.x + t * dx, y: a.y + t * dy))
    }

    /// Adds the finger's latest position. Doubling back along the tape takes it up again,
    /// so a strip can be shortened without lifting; crossing over it makes a loop as usual.
    static func extend(_ trail: [CGPoint], with p: CGPoint) -> [CGPoint] {
        guard let last = trail.last else { return [p] }
        guard distance(last, p) >= spacing else { return trail }
        if trail.count >= 2 {
            let prev = trail[trail.count - 2]
            let a = CGVector(dx: last.x - prev.x, dy: last.y - prev.y)
            let b = CGVector(dx: p.x - last.x, dy: p.y - last.y)
            let cosine = (a.dx * b.dx + a.dy * b.dy) / max(hypot(a.dx, a.dy) * hypot(b.dx, b.dy), 0.001)
            if cosine < -0.8 {
                for i in stride(from: trail.count - 2, through: 0, by: -1)
                where distance(p, toSegment: trail[i], trail[i + 1]) < 10 {
                    var kept = Array(trail[0...i])
                    // Drop points the new tip would sit on top of, so the tape keeps heading forward.
                    while kept.count > 1, distance(kept[kept.count - 1], p) < 10 { kept.removeLast() }
                    return kept + [p]
                }
            }
        }
        return trail + [p]
    }

    /// The finished shape: straight if it was meant to be, otherwise smoothed.
    static func finish(_ trail: [CGPoint]) -> [CGPoint] {
        guard let a = trail.first, let b = trail.last, trail.count > 2 else { return trail }
        if distance(a, b) > 0, trail.allSatisfy({ distance($0, toSegment: a, b) <= straightness }) { return [a, b] }
        var points = resample(trail, step: 8)
        for _ in 0..<2 { points = rounded(points) }
        return resample(points, step: 6)
    }

    /// Chaikin corner cutting; the two ends stay put.
    private static func rounded(_ p: [CGPoint]) -> [CGPoint] {
        guard p.count > 2 else { return p }
        var out = [p[0]]
        for i in 0..<(p.count - 1) {
            let a = p[i], b = p[i + 1]
            out.append(CGPoint(x: a.x * 0.75 + b.x * 0.25, y: a.y * 0.75 + b.y * 0.25))
            out.append(CGPoint(x: a.x * 0.25 + b.x * 0.75, y: a.y * 0.25 + b.y * 0.75))
        }
        out.append(p[p.count - 1])
        return out
    }

    /// Evenly spaced points along the line, keeping both ends.
    static func resample(_ points: [CGPoint], step: CGFloat) -> [CGPoint] {
        guard points.count > 1, step > 0 else { return points }
        var out = [points[0]]
        var carried: CGFloat = 0
        for (a, b) in zip(points, points.dropFirst()) {
            let d = distance(a, b)
            var along = step - carried
            while along < d {
                out.append(CGPoint(x: a.x + (b.x - a.x) * along / d, y: a.y + (b.y - a.y) * along / d))
                along += step
            }
            carried = d - (along - step)
        }
        let end = points[points.count - 1]
        if out.count > 1, distance(out[out.count - 1], end) < step / 3 { out.removeLast() }
        out.append(end)
        return out
    }
}

/// Rules for washi tape. Plain functions so they can be tested without UI.
enum TapePlacements {
    static func canUse(_ assetID: String, owned: Set<String>) -> Bool {
        guard let pack = StickerCatalog.pack(containingTape: assetID) else { return false }
        return StickerPlacements.canUse(pack, owned: owned)
    }

    private static func point(_ x: Double, _ y: Double, maxY: Double) -> TapePoint {
        let p = StickerPlacements.clamp(x: x, y: y, maxY: maxY)
        return TapePoint(x: p.x, y: p.y)
    }

    /// A new strip from a finger's trail on the page (points), or nil if it was too short.
    static func makeStrip(_ assetID: String, trail: [CGPoint], pageWidth: CGFloat,
                          maxY: Double = .greatestFiniteMagnitude, order: Int) -> PlacedTape? {
        let shape = TapePath.finish(trail)
        guard pageWidth > 0, shape.count > 1, TapePath.length(shape) >= TapeGeometry.minLength else { return nil }
        return PlacedTape(assetID: assetID,
                          points: shape.map { point(Double($0.x / pageWidth), Double($0.y / pageWidth), maxY: maxY) },
                          order: order)
    }

    static func makeStrip(_ assetID: String, from a: CGPoint, to b: CGPoint, pageWidth: CGFloat,
                          maxY: Double = .greatestFiniteMagnitude, order: Int) -> PlacedTape? {
        makeStrip(assetID, trail: [a, b], pageWidth: pageWidth, maxY: maxY, order: order)
    }

    // MARK: Storage

    /// Writes the draft once, when the entry is submitted. Unknown or unowned designs are left out.
    static func save(_ draft: [PlacedTape], for entry: Entry, owned: Set<String>, context: ModelContext) {
        for (i, t) in draft.sorted(by: { $0.order < $1.order }).enumerated()
        where StickerCatalog.tape(t.assetID) != nil && canUse(t.assetID, owned: owned) {
            context.insert(TapePlacement(id: t.id, entryID: entry.id, assetID: t.assetID,
                                         startX: t.startX, startY: t.startY, endX: t.endX, endY: t.endY,
                                         pathData: t.points.count > 2 ? try? JSONEncoder().encode(t.points) : nil,
                                         order: i))
        }
        try? context.save()
    }

    static func placements(for entryID: UUID, context: ModelContext) -> [TapePlacement] {
        let descriptor = FetchDescriptor<TapePlacement>(predicate: #Predicate { $0.entryID == entryID })
        return (try? context.fetch(descriptor)) ?? []
    }

    static func page(_ placements: [TapePlacement]) -> [PlacedTape] {
        placements.sorted { $0.order < $1.order }.map { p in
            let curve = p.pathData.flatMap { try? JSONDecoder().decode([TapePoint].self, from: $0) }
            if let curve, curve.count > 1 {
                return PlacedTape(id: p.id, assetID: p.assetID, points: curve, order: p.order)
            }
            return PlacedTape(id: p.id, assetID: p.assetID, startX: p.startX, startY: p.startY,
                              endX: p.endX, endY: p.endY, order: p.order)
        }
    }

    static func removeAll(entryID: UUID, context: ModelContext) {
        for p in placements(for: entryID, context: context) { context.delete(p) }
        try? context.save()
    }
}
