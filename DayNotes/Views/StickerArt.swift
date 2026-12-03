import SwiftUI

/// Sticker artwork. The starter sheet and goose captions are drawn in code (so they follow the
/// theme); pack artwork is a bundled PNG named after the asset ID. Both work offline.
/// An unknown ID draws a dashed square, so an old placement never makes a blank hole.
struct StickerArt: View {
    let assetID: String

    /// Asset IDs drawn in code.
    static let drawn: Set<String> = [
        "starter.star.marigold", "starter.star.blush", "starter.star.lavender",
        "starter.plane", "starter.washi.lavender", "starter.washi.blush",
        "goose.honk", "goose.smallwin", "goose.chaos", "goose.softday"
    ]

    private static let cache = NSCache<NSString, UIImage>()

    static func bundledImage(_ assetID: String) -> UIImage? {
        if let cached = cache.object(forKey: assetID as NSString) { return cached }
        guard let url = Bundle.main.url(forResource: assetID, withExtension: "png"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: assetID as NSString)
        return image
    }

    static func hasArt(_ assetID: String) -> Bool { drawn.contains(assetID) || bundledImage(assetID) != nil }

    var body: some View {
        art
            .aspectRatio(1, contentMode: .fit)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var art: some View {
        switch assetID {
        case "starter.star.marigold": star(Ink.marigold, seed: 3)
        case "starter.star.blush": star(Ink.blush, seed: 5)
        case "starter.star.lavender": star(Ink.lavender, seed: 8)
        case "starter.plane": plane
        case "starter.washi.lavender": washi(Ink.lavender, seed: 4)
        case "starter.washi.blush": washi(Ink.blush, seed: 9)
        case "goose.honk": caption("honk.", Ink.marigold.opacity(0.55), seed: 11)
        case "goose.smallwin": caption("small win", Ink.sage.opacity(0.6), seed: 12)
        case "goose.chaos": caption("chaos day", Ink.blush.opacity(0.7), seed: 13)
        case "goose.softday": caption("soft day", Ink.lavender.opacity(0.75), seed: 14)
        default: bundled
        }
    }

    @ViewBuilder private var bundled: some View {
        if let image = Self.bundledImage(assetID) {
            if assetID.hasPrefix("oreo-doodle.") {
                // Oreo's line icons take their color from the page, one steady color each.
                Image(uiImage: image).renderingMode(.template).resizable().scaledToFit()
                    .foregroundStyle(lineColor)
                    .padding(4)
            } else {
                Image(uiImage: image).resizable().interpolation(.medium).scaledToFit()
                    .padding(2)
            }
        } else {
            unknown
        }
    }

    private var lineColor: Color {
        let colors = [Ink.tomato, Ink.graphite, Ink.lavenderDeep, Ink.marigold, Ink.sage]
        return colors[assetID.unicodeScalars.reduce(0) { $0 + Int($1.value) } % colors.count]
    }

    private func star(_ color: Color, seed: Int) -> some View {
        ZStack {
            SketchStar(seed: seed).fill(color)
            SketchStar(seed: seed).stroke(Ink.graphite, style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
        }
        .padding(6)
        .rotationEffect(.degrees(Double(seed % 3) * 6 - 6))
    }

    private var plane: some View {
        ZStack {
            PlaneShape().fill(Ink.paperDeep)
            PlaneShape().stroke(Ink.graphite, style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
            PlaneFold().stroke(Ink.pencil, style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
        }
        .padding(7)
    }

    private func washi(_ color: Color, seed: Int) -> some View {
        GeometryReader { geo in
            ZStack {
                SketchRect(seed: seed, wobble: 1.2).fill(color.opacity(0.75))
                SketchRect(seed: seed, wobble: 1.2).stroke(Ink.graphite.opacity(0.5), lineWidth: 1)
                Squiggle().stroke(Ink.graphite.opacity(0.25), lineWidth: 1).padding(.vertical, 4)
            }
            .frame(width: geo.size.width, height: geo.size.height * 0.4)
            .rotationEffect(.degrees(-12))
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
    }

    private func caption(_ text: String, _ color: Color, seed: Int) -> some View {
        ZStack {
            SketchRect(seed: seed, wobble: 1.4).fill(color)
            SketchRect(seed: seed, wobble: 1.4).stroke(Ink.graphite.opacity(0.8), lineWidth: 1.5)
            Text(text)
                .font(.title(16, relativeTo: .caption))
                .foregroundStyle(Ink.graphite)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.4)
                .lineLimit(2)
                .padding(6)
        }
        .padding(.vertical, 12)
        .rotationEffect(.degrees(Double(seed % 3) * 4 - 4))
    }

    private var unknown: some View {
        SketchRect(seed: 2).stroke(Ink.pencil, style: StrokeStyle(lineWidth: 1.4, dash: [4, 4]))
            .padding(10)
    }
}

private struct PlaneShape: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y) }
        var path = Path()
        path.move(to: p(0.02, 0.48))
        path.addLine(to: p(0.98, 0.04))
        path.addLine(to: p(0.42, 0.98))
        path.addLine(to: p(0.40, 0.62))
        path.closeSubpath()
        return path
    }
}

private struct PlaneFold: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.40, y: rect.minY + rect.height * 0.62))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.98, y: rect.minY + rect.height * 0.04))
        return path
    }
}

// MARK: - Stickers on a page

/// Draws stickers over a page at their free positions. With `onMove` set (decorating), each one
/// can be dragged anywhere, and tapped to show its remove button. Without it, touches pass through.
struct StickerLayer: View {
    let stickers: [PlacedSticker]
    var size: CGFloat = 64
    var onMove: ((UUID, Double, Double) -> Void)?
    var onRemove: ((UUID) -> Void)?
    /// A placed sticker is being held; the point is the finger (global), nil once let go.
    var onHold: ((PlacedSticker, CGPoint?) -> Void)?
    /// Whether letting go at this finger position (global) throws the sticker away.
    var discards: ((CGPoint) -> Bool)?
    @State private var selected: UUID?

    var body: some View {
        GeometryReader { geo in
            ForEach(stickers) { sticker in
                StickerOnPage(
                    sticker: sticker,
                    size: size,
                    page: geo.size,
                    selected: selected == sticker.id,
                    onTap: { selected = selected == sticker.id ? nil : sticker.id },
                    onMove: onMove,
                    onRemove: onRemove,
                    onHold: onHold,
                    discards: discards,
                    isNewest: sticker.id == stickers.last?.id
                )
            }
        }
        .allowsHitTesting(onMove != nil)
        .onChange(of: onMove == nil) { _, _ in selected = nil }
    }
}

private struct StickerOnPage: View {
    let sticker: PlacedSticker
    let size: CGFloat
    let page: CGSize
    let selected: Bool
    let onTap: () -> Void
    let onMove: ((UUID, Double, Double) -> Void)?
    let onRemove: ((UUID) -> Void)?
    let onHold: ((PlacedSticker, CGPoint?) -> Void)?
    let discards: ((CGPoint) -> Bool)?
    /// The sticker placed last, which the tour points at.
    var isNewest = false
    @GestureState private var drag: CGSize = .zero
    @GestureState private var finger: CGPoint?

    /// Over the bin the page copy hides; the editor draws the one under the finger.
    private var overBin: Bool { finger.map { discards?($0) ?? false } ?? false }

    private var editable: Bool { onMove != nil }

    /// A small tilt that stays the same for a given sticker.
    private var tilt: Double { Double(Int(sticker.id.uuid.0) % 17 - 8) }

    private var center: CGPoint {
        CGPoint(x: sticker.x * page.width, y: sticker.y * page.width)
    }

    var body: some View {
        StickerArt(assetID: sticker.assetID)
            .frame(width: size, height: size)
            .rotationEffect(.degrees(tilt))
            .overlay {
                if editable && (selected || drag != .zero) {
                    SketchRect(seed: 131, wobble: 1.4)
                        .stroke(Ink.lavenderDeep, style: StrokeStyle(lineWidth: 1.6, dash: [5, 4]))
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .highPriorityGesture(
                DragGesture(minimumDistance: 3, coordinateSpace: .global)
                    .updating($drag) { value, state, _ in state = value.translation }
                    .updating($finger) { value, state, _ in state = value.location }
                    .onChanged { onHold?(sticker, $0.location) }
                    .onEnded { value in
                        onHold?(sticker, nil)
                        if discards?(value.location) == true {
                            onRemove?(sticker.id)
                        } else {
                            move(by: value.translation)
                        }
                    }
            )
            // Also fires if the system interrupts the drag.
            .onChange(of: finger == nil) { _, released in
                if released { onHold?(sticker, nil) }
            }
            .accessibilityElement()
            .accessibilityLabel("\(StickerCatalog.sticker(sticker.assetID)?.name ?? "Sticker") sticker")
            .accessibilityActions {
                if editable {
                    Button("Remove") { onRemove?(sticker.id) }
                    Button("Move up") { move(by: CGSize(width: 0, height: -40)) }
                    Button("Move down") { move(by: CGSize(width: 0, height: 40)) }
                    Button("Move left") { move(by: CGSize(width: -40, height: 0)) }
                    Button("Move right") { move(by: CGSize(width: 40, height: 0)) }
                }
            }
            .overlay(alignment: .topTrailing) {
                if editable && selected {
                    Button { onRemove?(sticker.id) } label: {
                        ZStack {
                            SketchCircle(seed: 132, wobble: 0.6).fill(Ink.paper)
                            SketchCircle(seed: 132, wobble: 0.6).stroke(Ink.graphite, lineWidth: 1.4)
                            Text("×").font(.hand(20)).foregroundStyle(Ink.tomato)
                        }
                        .frame(width: 28, height: 28)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .offset(x: 18, y: -18)
                    .accessibilityLabel("Remove sticker")
                }
            }
            .opacity(overBin ? 0 : 1)
            .modifier(TourSpotIf(spot: .placed, when: isNewest))
            .position(x: center.x + drag.width, y: center.y + drag.height)
    }

    private func move(by translation: CGSize) {
        guard page.width > 0 else { return }
        let p = StickerPlacements.clamp(
            x: Double((center.x + translation.width) / page.width),
            y: Double((center.y + translation.height) / page.width),
            maxY: Double(page.height / page.width)
        )
        onMove?(sticker.id, p.x, p.y)
    }
}
