import SwiftUI

enum DiaryDate {
    static func text(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
            + " · " + date.formatted(date: .omitted, time: .shortened)
    }
}

/// A taped-in picture. It fills its frame from an overlay so a wide one never widens the page.
/// `scale` shrinks width and height together, keeping the picture's shape, centred on the page.
struct PagePhoto<Content: View, Controls: View>: View {
    static var fullHeight: CGFloat { 240 }

    var scale: Double = 1
    @ViewBuilder var content: () -> Content
    /// Editor only: drawn over the picture.
    @ViewBuilder var controls: () -> Controls

    var body: some View {
        CentredShare(share: scale, fullHeight: Self.fullHeight) {
            Color.clear
                .overlay { content() }
                .clipped()
                .clipShape(SketchRect(seed: 70))
                .overlay { SketchRect(seed: 70).stroke(Ink.graphite.opacity(0.85), lineWidth: 1.6) }
                .overlay(alignment: .top) { Tape(seed: 4, color: Ink.marigold, angle: 4).offset(y: -10) }
                .overlay { controls() }
        }
    }
}

extension PagePhoto where Controls == EmptyView {
    init(scale: Double = 1, @ViewBuilder content: @escaping () -> Content) {
        self.init(scale: scale, content: content, controls: { EmptyView() })
    }
}

/// Gives its one child a share of the full width and the same share of the full height.
private struct CentredShare: Layout {
    let share: Double
    let fullHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.replacingUnspecifiedDimensions().width, height: fullHeight * share)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let size = ProposedViewSize(width: bounds.width * share, height: bounds.height)
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: size)
    }
}

/// One diary page, drawn the same way when reading an entry and when writing one: date, then
/// writing and taped pictures in order, and a layer of stickers that can sit anywhere on top.
/// Sticker positions are relative to this view, so keep editor-only controls outside it.
struct DiaryPage<Content: View>: View {
    let dateText: String
    /// The prompt question, shown under the date.
    var question: String?
    /// Editor only: remove the question, or tap it for new ones.
    var onDismissQuestion: (() -> Void)?
    var onTapQuestion: (() -> Void)?
    let stickers: [PlacedSticker]
    var tapes: [PlacedTape] = []
    var decorating = false
    /// A sticker from the collection is being held over the page.
    var highlighted = false
    var onMove: ((UUID, Double, Double) -> Void)?
    var onRemove: ((UUID) -> Void)?
    var onHold: ((PlacedSticker, CGPoint?) -> Void)?
    var discards: ((CGPoint) -> Bool)?
    /// The tape design being placed (tape placement mode).
    var tapePlacing: String?
    var onAddTape: ((PlacedTape) -> Void)?
    /// The writing and pictures, top to bottom.
    @ViewBuilder var content: () -> Content

    @State private var width: CGFloat = 0

    private let stickerSize: CGFloat = 64
    private var editing: Bool { decorating && onMove != nil }

    /// Tall enough to hold every sticker, plus some blank paper to drop onto while decorating.
    private var minHeight: CGFloat {
        let stickerLow = stickers.map { CGFloat($0.y) * width + stickerSize / 2 }.max() ?? 0
        let tapeLow = tapes.flatMap(\.points).map { CGFloat($0.y) * width + TapeArt.width / 2 }.max() ?? 0
        let lowest = max(stickerLow, tapeLow)
        return max(lowest, editing ? 440 : 0)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(dateText)
                .font(.title(20, relativeTo: .headline))
                .foregroundStyle(Ink.graphite)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background {
                    Wash(seed: 33).fill(Ink.lavender.opacity(0.6)).accessibilityHidden(true)
                }

            if let question {
                QuestionNote(text: question, onDismiss: onDismissQuestion, onTap: onTapQuestion)
            }

            content().frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background {
            if highlighted {
                SketchRect(seed: 130, wobble: 1.4)
                    .fill(Ink.lavender.opacity(0.22))
                    .overlay { SketchRect(seed: 130, wobble: 1.4).stroke(Ink.lavenderDeep, style: StrokeStyle(lineWidth: 2, dash: [6, 4])) }
                    .padding(-8)
                    .accessibilityHidden(true)
            }
        }
        .overlay {
            // Tape sits on the page, under the stickers, in its own layer.
            TapeLayer(tapes: tapes, placing: editing ? tapePlacing : nil, onAdd: onAddTape)
        }
        .overlay {
            // While drawing tape, stickers let touches through so a stroke can start anywhere.
            StickerLayer(stickers: stickers, size: stickerSize,
                         onMove: editing && tapePlacing == nil ? onMove : nil,
                         onRemove: editing && tapePlacing == nil ? onRemove : nil,
                         onHold: onHold, discards: discards)
        }
    }
}

/// The popped question on a slip of paper. Laid out the same with or without its x, so the
/// page below it sits identically while writing and while reading.
private struct QuestionNote: View {
    let text: String
    let onDismiss: (() -> Void)?
    let onTap: (() -> Void)?

    var body: some View {
        Text(text)
            .font(.hand(18))
            .foregroundStyle(Ink.graphite)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
            .padding(.leading, 16)
            .padding(.trailing, 48)
            .padding(.vertical, 8)
            .sketchBox(seed: 40, fill: Ink.blush.opacity(0.5))
            .contentShape(Rectangle())
            .onTapGesture { onTap?() }
            .overlay(alignment: .trailing) {
                if let onDismiss {
                    Button(action: onDismiss) {
                        Text("×").font(.hand(26)).foregroundStyle(Ink.graphite).frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Dismiss question")
                }
            }
            .overlay(alignment: .topLeading) {
                Sparkle()
                    .stroke(Ink.lavenderDeep, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .frame(width: 14, height: 14)
                    .offset(x: -10, y: -12)
                    .accessibilityHidden(true)
            }
    }
}

/// Decorate: a hand-drawn magic wand.
struct WandButton: View {
    var active = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            WandDoodle()
                .frame(width: 34, height: 34)
                .frame(width: 56, height: 48)
                .background {
                    Wash(seed: 44).fill(active ? Ink.lavender.opacity(0.9) : Ink.marigold.opacity(0.28))
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(active ? "Hide stickers" : "Decorate")
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

struct WandDoodle: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                // The stick, with a pale tip band.
                Path { p in
                    p.move(to: CGPoint(x: w * 0.08, y: w * 0.94))
                    p.addQuadCurve(to: CGPoint(x: w * 0.56, y: w * 0.46), control: CGPoint(x: w * 0.30, y: w * 0.68))
                }
                .stroke(Ink.graphite, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                Path { p in
                    p.move(to: CGPoint(x: w * 0.40, y: w * 0.615))
                    p.addLine(to: CGPoint(x: w * 0.49, y: w * 0.53))
                }
                .stroke(Ink.paper, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))

                SketchStar(seed: 21).fill(Ink.marigold)
                    .frame(width: w * 0.54, height: w * 0.54)
                    .position(x: w * 0.68, y: w * 0.32)
                SketchStar(seed: 21).stroke(Ink.graphite, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                    .frame(width: w * 0.54, height: w * 0.54)
                    .position(x: w * 0.68, y: w * 0.32)

                // Little twinkles.
                Path { p in
                    for (x, y, r) in [(0.22, 0.22, 0.11), (0.88, 0.74, 0.09), (0.12, 0.52, 0.06)] {
                        p.move(to: CGPoint(x: w * (x - r), y: w * y))
                        p.addLine(to: CGPoint(x: w * (x + r), y: w * y))
                        p.move(to: CGPoint(x: w * x, y: w * (y - r)))
                        p.addLine(to: CGPoint(x: w * x, y: w * (y + r)))
                    }
                }
                .stroke(Ink.lavenderDeep, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Covers the sticker collection while a sticker is held: let go here to throw it away.
struct BinZone: View {
    /// The held sticker is over the zone, so letting go bins it.
    let armed: Bool

    var body: some View {
        ZStack {
            Ink.paperDeep
            SketchRect(seed: 140, wobble: 1.6)
                .fill(armed ? Ink.blush.opacity(0.75) : Ink.paper)
                .padding(12)
            SketchRect(seed: 140, wobble: 1.6)
                .stroke(armed ? Ink.tomato : Ink.pencil, style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                .padding(12)
            VStack(spacing: 8) {
                BinDoodle(open: armed)
                    .frame(width: 62, height: 70)
                Text(armed ? "Let go to bin it" : "Drag here to bin it")
                    .font(.hand(19))
                    .foregroundStyle(Ink.graphite)
            }
            .padding(16)
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sticker bin")
    }
}

/// A pencil-drawn bin. The lid lifts when something is about to go in.
struct BinDoodle: View {
    let open: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let line = StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)
            ZStack {
                // Body, slightly narrower at the bottom, with two ribs.
                Path { p in
                    p.move(to: CGPoint(x: w * 0.17, y: h * 0.34))
                    p.addLine(to: CGPoint(x: w * 0.25, y: h * 0.95))
                    p.addQuadCurve(to: CGPoint(x: w * 0.76, y: h * 0.94), control: CGPoint(x: w * 0.50, y: h * 0.99))
                    p.addLine(to: CGPoint(x: w * 0.84, y: h * 0.33))
                    p.closeSubpath()
                }
                .fill(Ink.paper)
                Path { p in
                    p.move(to: CGPoint(x: w * 0.17, y: h * 0.34))
                    p.addLine(to: CGPoint(x: w * 0.25, y: h * 0.95))
                    p.addQuadCurve(to: CGPoint(x: w * 0.76, y: h * 0.94), control: CGPoint(x: w * 0.50, y: h * 0.99))
                    p.addLine(to: CGPoint(x: w * 0.84, y: h * 0.33))
                    p.closeSubpath()
                    p.move(to: CGPoint(x: w * 0.38, y: h * 0.46))
                    p.addLine(to: CGPoint(x: w * 0.40, y: h * 0.82))
                    p.move(to: CGPoint(x: w * 0.63, y: h * 0.46))
                    p.addLine(to: CGPoint(x: w * 0.61, y: h * 0.82))
                }
                .stroke(Ink.graphite, style: line)

                // Lid and its handle.
                Path { p in
                    p.move(to: CGPoint(x: w * 0.06, y: h * 0.27))
                    p.addQuadCurve(to: CGPoint(x: w * 0.95, y: h * 0.26), control: CGPoint(x: w * 0.50, y: h * 0.23))
                    p.move(to: CGPoint(x: w * 0.36, y: h * 0.24))
                    p.addQuadCurve(to: CGPoint(x: w * 0.64, y: h * 0.24), control: CGPoint(x: w * 0.50, y: h * 0.03))
                }
                .stroke(Ink.graphite, style: line)
                .rotationEffect(.degrees(open ? -22 : 0), anchor: UnitPoint(x: 0.06, y: 0.27))
                .offset(y: open ? -4 : 0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: open)
            }
        }
        .accessibilityHidden(true)
    }
}

/// How tall the sticker collection can be pulled.
enum TrayHeight {
    static let collapsed: CGFloat = 220

    /// Collapsed, half way, and tall. The tall stop leaves room to still see the page.
    static func stops(available: CGFloat) -> [CGFloat] {
        let tall = max(collapsed, available * 0.64)
        let middle = (collapsed + tall) / 2
        return tall - collapsed < 80 ? [collapsed, tall] : [collapsed, middle, tall]
    }

    static func clamp(_ height: CGFloat, available: CGFloat) -> CGFloat {
        min(max(height, collapsed), stops(available: available).last ?? collapsed)
    }

    /// The stop nearest to where a drag was heading.
    static func snap(_ height: CGFloat, available: CGFloat) -> CGFloat {
        stops(available: available).min { abs($0 - height) < abs($1 - height) } ?? collapsed
    }
}

/// The sticker collection. Pull the line at its top upward to see more at once.
/// Pull a sticker straight out onto the page (or tap it). Locked packs lead to the shop.
struct StickerTray: View {
    @Environment(StoreManager.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Height of the screen the tray sits in.
    let available: CGFloat
    let onTap: (Sticker) -> Void
    /// A tape design was tapped (to start placing it, or the shop if it's locked).
    var onTape: (TapeDesign) -> Void = { _ in }
    /// A sticker is being pulled out; the point is the finger, in the editor's coordinate space.
    let onDrag: (Sticker, CGPoint) -> Void
    let onDrop: (Sticker, CGPoint) -> Void
    let onDragCancel: () -> Void
    let onShop: () -> Void
    let onClose: () -> Void
    /// Open one step taller, so the tour's sticker and tape are both in view.
    var roomy = false

    @State private var height = TrayHeight.collapsed
    @State private var dragStart: CGFloat?
    @State private var packID = StickerCatalog.starter.id

    private var pack: StickerPack { StickerCatalog.pack(id: packID) ?? StickerCatalog.starter }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            handle
            packTabs
            ScrollView {
                if !pack.tapes.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Washi tape · tap one, then draw on your page")
                            .font(.hand(15))
                            .foregroundStyle(Ink.pencil)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(pack.tapes) { tape in
                                    Button { onTape(tape) } label: {
                                        TapeSwatch(assetID: tape.id)
                                            .opacity(store.canUse(pack) ? 1 : 0.4)
                                            .overlay(alignment: .trailing) {
                                                if !store.canUse(pack) {
                                                    Image(systemName: "lock.fill").font(.caption).foregroundStyle(Ink.graphite)
                                                }
                                            }
                                            .frame(minHeight: 44)
                                    }
                                    .buttonStyle(.plain)
                                    .modifier(TourSpotIf(spot: .tape, when: tape.id == StickerCatalog.starter.tapes.first?.id))
                                    .accessibilityLabel(store.canUse(pack) ? tape.name : "\(tape.name), locked")
                                    .accessibilityHint(store.canUse(pack) ? "Then draw on your page" : "Opens the sticker shop")
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 8)], spacing: 8) {
                    ForEach(pack.stickers) { sticker in
                        cell(sticker, usable: store.canUse(pack))
                            .modifier(TourSpotIf(spot: .sticker, when: sticker.id == StickerCatalog.starter.stickers.first?.id))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
            }
            .id(packID)
        }
        .frame(height: TrayHeight.clamp(height, available: available))
        .background(Ink.paperDeep.opacity(0.6))
        .clipped()
        .onAppear {
            if roomy { height = TrayHeight.stops(available: available).dropFirst().first ?? height }
        }
    }

    /// One tab per pack, so any pack is a tap away without scrolling past the others.
    private var packTabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(StickerCatalog.released) { p in
                    Button { packID = p.id } label: {
                        HStack(spacing: 4) {
                            if !store.canUse(p) {
                                Image(systemName: "lock.fill").font(.caption2)
                            }
                            Text(p.name).font(.hand(17))
                        }
                        .foregroundStyle(Ink.graphite)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 44)
                        .background {
                            if p.id == packID { Wash(seed: 45).fill(Ink.lavender.opacity(0.8)) }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(p.id == packID ? .isSelected : [])
                }
            }
            .padding(.horizontal, 12)
        }
    }

    /// The line along the top, with a short grip. The whole header drags.
    private var handle: some View {
        VStack(spacing: 0) {
            SketchLine(seed: 9)
                .stroke(Ink.graphite.opacity(0.7), lineWidth: 1.5)
                .frame(height: 4)
            SketchLine(seed: 10)
                .stroke(Ink.graphite, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .frame(width: 52, height: 4)
                .padding(.top, 8)
            HStack {
                Text("Drag one onto your page.")
                    .font(.hand(16))
                    .foregroundStyle(Ink.graphite)
                Spacer(minLength: 4)
                HandButton(title: "Shop", color: Ink.tomato, action: onShop)
                HandButton(title: "Done", action: onClose)
            }
            .padding(.horizontal, 16)
        }
        .contentShape(Rectangle())
        .gesture(
            // Global space: the handle moves while it is being dragged.
            DragGesture(minimumDistance: 4, coordinateSpace: .global)
                .onChanged { value in
                    let start = dragStart ?? height
                    dragStart = start
                    height = TrayHeight.clamp(start - value.translation.height, available: available)
                }
                .onEnded { value in
                    let start = dragStart ?? height
                    dragStart = nil
                    settle(TrayHeight.snap(start - value.predictedEndTranslation.height, available: available))
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Show more stickers") { settle(TrayHeight.stops(available: available).last ?? height) }
        .accessibilityAction(named: "Show fewer stickers") { settle(TrayHeight.collapsed) }
    }

    private func settle(_ target: CGFloat) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) { height = target }
    }

    @ViewBuilder
    private func cell(_ sticker: Sticker, usable: Bool) -> some View {
        let art = StickerArt(assetID: sticker.id)
            .frame(width: 52, height: 52)
            .padding(4)
            .frame(minWidth: 60, minHeight: 60)
            .opacity(usable ? 1 : 0.35)
            .overlay(alignment: .bottomTrailing) {
                if !usable {
                    Image(systemName: "lock.fill").font(.caption).foregroundStyle(Ink.graphite).padding(4)
                }
            }
        if usable {
            Button { onTap(sticker) } label: { art }
                .buttonStyle(.plain)
                .modifier(PullOut(
                    onDrag: { onDrag(sticker, $0) },
                    onDrop: { onDrop(sticker, $0) },
                    onCancel: onDragCancel
                ))
                .accessibilityLabel(sticker.name)
                .accessibilityHint("Adds it to the page")
        } else {
            Button(action: onShop) { art }
                .buttonStyle(.plain)
                .accessibilityLabel("\(sticker.name), locked")
                .accessibilityHint("Opens the sticker shop")
        }
    }
}

/// Lets a sticker be dragged straight out of the collection, with no press-and-hold first.
/// It takes priority over the collection's scrolling, which still works between the stickers.
private struct PullOut: ViewModifier {
    let onDrag: (CGPoint) -> Void
    let onDrop: (CGPoint) -> Void
    let onCancel: () -> Void
    @GestureState private var active = false

    func body(content: Content) -> some View {
        content
            .highPriorityGesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .named("editor"))
                    .updating($active) { _, state, _ in state = true }
                    .onChanged { onDrag($0.location) }
                    .onEnded { onDrop($0.location) }
            )
            // Also fires if the system interrupts the drag, so no sticker is left floating.
            .onChange(of: active) { _, dragging in
                if !dragging { onCancel() }
            }
    }
}
