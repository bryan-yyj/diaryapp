import SwiftUI

/// The guided tour: the real screen, darkened, with one thing lit and circled at a time and a short note about it.
/// Most of it is hands-on: the writer taps the real buttons to get into a page and decorate it.
/// Shown on first launch, and again from Settings > About > How it works.
enum Tour {
    /// Home tour seen. Clearing it (Settings > How it works) replays both tours.
    static let seenKey = "seenTutorial"
    /// Editor tour seen. Shown the first time a new entry is opened.
    static let seenEditorKey = "seenEditorTour"

    /// Controls the tour can point at.
    enum Spot: Hashable {
        case calendar, add, diary, today, settings, more, wand, sticker, tape, tapeDone, save
        /// Places on the page: where to drop the sticker, the sticker just placed, where to trace.
        case dropZone, placed, trace
    }

    /// Things the writer does that move the tour along.
    enum Action: Equatable { case openMenu, openDiary, openDecorate, addSticker, moveSticker, pickTape, drawTape, finishTape, closeDecorate }

    struct Step: Identifiable, Equatable {
        let id: Int
        /// nil: no control to point at, the note sits in the middle.
        let spot: Spot?
        let title: String
        let text: String
        /// The step waits for the writer to do this. nil: just read and tap Next.
        var action: Action?
        /// A second lit area: where the thing in `spot` should end up.
        var destination: Spot?
        /// A hands-on step that can also be passed with Next (drawing has no VoiceOver way).
        var optional = false

        var showsNext: Bool { action == nil || optional }
    }

    static let home: [Step] = [
        Step(id: 0, spot: nil, title: "Welcome to Paper Trail",
             text: "Your private diary. It stays on your phone. Let's make a page together."),
        Step(id: 1, spot: .calendar, title: "Your month",
             text: "Tap a date to open its diary. A dot means you wrote something that day."),
        Step(id: 2, spot: .today, title: "Back to today",
             text: "Jumps straight back to today."),
        Step(id: 3, spot: .settings, title: "Settings",
             text: "Themes, backups, and this tour again if you need it."),
        Step(id: 4, spot: .add, title: "Your turn",
             text: "Tap + to add an entry.", action: .openMenu),
        Step(id: 5, spot: .diary, title: "Open your diary",
             text: "Tap Diary for a fresh page.", action: .openDiary)
    ]

    static let editor: [Step] = [
        Step(id: 0, spot: nil, title: "Your page",
             text: "Write anything here. A floating bubble gives you a question. Your page is kept if you leave."),
        Step(id: 1, spot: .more, title: "Photo and lock",
             text: "This + adds a photo, or locks the entry."),
        Step(id: 2, spot: .wand, title: "Decorate",
             text: "Tap the wand.", action: .openDecorate),
        Step(id: 3, spot: .sticker, title: "Add a sticker",
             text: "Drag the circled star into the dotted box. Or just tap it.",
             action: .addSticker, destination: .dropZone),
        Step(id: 4, spot: .placed, title: "Move it around",
             text: "Drag your star somewhere else. Later, tap it then x to remove it.",
             action: .moveSticker, optional: true),
        Step(id: 5, spot: .tape, title: "Washi tape",
             text: "Tap the circled tape to pick it up.", action: .pickTape),
        Step(id: 6, spot: .trace, title: "Stick it down",
             text: "Put your finger on Start and trace the dotted line.", action: .drawTape, optional: true),
        Step(id: 7, spot: .tapeDone, title: "Nice",
             text: "That's your tape. Tap Done.", action: .finishTape),
        Step(id: 8, spot: .wand, title: "Put them away",
             text: "Tap the wand again.", action: .closeDecorate),
        Step(id: 9, spot: .save, title: "Save it",
             text: "Once it's saved, you can't edit it. Only practising? Throw this page away from +.")
    ]

    /// Where the tour goes after the writer does something. `steps.count` means it's over;
    /// an unrelated action leaves it where it is.
    static func index(after action: Action, at index: Int, in steps: [Step]) -> Int {
        guard steps.indices.contains(index) else { return index }
        if steps[index].action == action { return index + 1 }
        // Tape put down before anything was drawn: back to picking one up.
        if action == .finishTape, steps[index].action == .drawTape,
           let pick = steps.firstIndex(where: { $0.action == .pickTape }) { return pick }
        // The collection was closed early: skip the rest of decorating.
        if action == .closeDecorate,
           let open = steps.firstIndex(where: { $0.action == .openDecorate }),
           let close = steps.firstIndex(where: { $0.action == .closeDecorate }),
           index > open, index < close { return close + 1 }
        return index
    }

    /// The middle of the note: in the free strip nearest the first lit area that it fits in,
    /// so it never covers what the writer has to touch.
    static func noteCenter(avoiding holes: [CGRect], noteHeight: CGFloat, in size: CGSize) -> CGFloat {
        guard let main = holes.first else { return size.height / 2 }
        let top: CGFloat = 56, bottom = size.height - 24, margin: CGFloat = 10
        var gaps: [(low: CGFloat, high: CGFloat)] = []
        var edge = top
        for hole in holes.sorted(by: { $0.minY < $1.minY }) {
            if hole.minY > edge { gaps.append((edge, hole.minY)) }
            edge = max(edge, hole.maxY)
        }
        if bottom > edge { gaps.append((edge, bottom)) }
        func distance(_ g: (low: CGFloat, high: CGFloat)) -> CGFloat { max(g.low - main.maxY, main.minY - g.high, 0) }
        if let g = gaps.filter({ $0.high - $0.low >= noteHeight + margin * 2 }).min(by: { distance($0) < distance($1) }) {
            return g.low >= main.maxY - 1 ? g.low + margin + noteHeight / 2 : g.high - margin - noteHeight / 2
        }
        let widest = gaps.max { $0.high - $0.low < $1.high - $1.low }
        let middle = widest.map { ($0.low + $0.high) / 2 } ?? size.height / 2
        return min(max(middle, top + noteHeight / 2), bottom - noteHeight / 2)
    }

    /// Small, roughly square controls get a circle; anything big or long gets a box.
    static func isRound(_ target: CGRect) -> Bool {
        let ratio = target.width / max(target.height, 1)
        return max(target.width, target.height) <= 120 && ratio > 0.6 && ratio < 1.7
    }

    /// The hole around a control, with breathing room. Circles are squared up so they stay round.
    static func spotlight(_ target: CGRect) -> CGRect {
        guard isRound(target) else { return target.insetBy(dx: -10, dy: -10) }
        let side = max(target.width, target.height) + 18
        return CGRect(x: target.midX - side / 2, y: target.midY - side / 2, width: side, height: side)
    }
}

private struct TourSpotKey: PreferenceKey {
    static let defaultValue: [Tour.Spot: Anchor<CGRect>] = [:]
    static func reduce(value: inout [Tour.Spot: Anchor<CGRect>], nextValue: () -> [Tour.Spot: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Marks a control the tour can point at.
    func tourSpot(_ spot: Tour.Spot) -> some View {
        anchorPreference(key: TourSpotKey.self, value: .bounds) { [spot: $0] }
    }

    /// Lays the tour over this view while `steps` is non-empty.
    func coachMarks(_ steps: [Tour.Step], step: Binding<Int>, onFinish: @escaping () -> Void) -> some View {
        overlayPreferenceValue(TourSpotKey.self) { anchors in
            if !steps.isEmpty, steps.indices.contains(step.wrappedValue) {
                GeometryReader { proxy in
                    CoachMarkOverlay(
                        steps: steps,
                        index: step,
                        targets: anchors.mapValues { proxy[$0] },
                        size: proxy.size,
                        onFinish: onFinish
                    )
                }
                .ignoresSafeArea()
                .transition(.opacity)
            }
        }
    }
}

private struct CoachMarkOverlay: View {
    let steps: [Tour.Step]
    @Binding var index: Int
    let targets: [Tour.Spot: CGRect]
    let size: CGSize
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var step: Tour.Step { steps[index] }
    private var isLast: Bool { index == steps.count - 1 }
    private var hole: CGRect? { lit(step.spot) }
    private var destination: CGRect? { lit(step.destination) }
    private var holes: [CGRect] { [hole, destination].compactMap { $0 } }
    @State private var noteHeight: CGFloat = 190

    private func lit(_ spot: Tour.Spot?) -> CGRect? { spot.flatMap { targets[$0] }.map(Tour.spotlight) }

    /// What the note must stay off: the lit areas, and the arrow running between them.
    private var keepClear: [CGRect] {
        guard let hole, let destination, hole.minY > destination.maxY else { return holes }
        return holes + [CGRect(x: 0, y: destination.maxY, width: size.width, height: hole.minY - destination.maxY)]
    }

    private var dim: Path {
        Path { p in
            p.addRect(CGRect(origin: .zero, size: size))
            for h in holes {
                if Tour.isRound(h) { p.addEllipse(in: h) } else { p.addRoundedRect(in: h, cornerSize: CGSize(width: 18, height: 18)) }
            }
        }
    }

    @ViewBuilder
    private var ring: some View {
        if let hole {
            Group {
                if Tour.isRound(hole) {
                    SketchCircle(seed: 190 + index, wobble: 2).stroke(Ink.marigold, lineWidth: 4)
                } else {
                    SketchRect(seed: 190 + index, wobble: 2.4).stroke(Ink.marigold, lineWidth: 4)
                }
            }
            .frame(width: hole.width + 8, height: hole.height + 8)
            .position(x: hole.midX, y: hole.midY)
        }
    }

    /// Drawn guides: an arrow to where the sticker goes, or the line to trace with tape.
    @ViewBuilder
    private var guides: some View {
        if let destination {
            SketchRect(seed: 199, wobble: 1.6)
                .stroke(Ink.marigold, style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
                .frame(width: destination.width, height: destination.height)
                .position(x: destination.midX, y: destination.midY)
            Text("Here")
                .font(.title(22, relativeTo: .title3))
                .foregroundStyle(Ink.graphite)
                .position(x: destination.midX, y: destination.midY)
            if let hole {
                arrow(from: CGPoint(x: hole.midX, y: hole.minY - 6),
                      to: CGPoint(x: destination.midX, y: destination.maxY + 8), color: Ink.marigold)
            }
        }
        if step.spot == .trace, let area = targets[.trace] {
            let start = CGPoint(x: area.minX + 36, y: area.midY + 10)
            arrow(from: start, to: CGPoint(x: area.maxX - 22, y: area.midY - 10), color: Ink.tomato)
            SketchCircle(seed: 200, wobble: 0.8)
                .fill(Ink.tomato)
                .frame(width: 22, height: 22)
                .position(start)
            Text("Start")
                .font(.title(18, relativeTo: .body))
                .foregroundStyle(Ink.graphite)
                .position(x: start.x + 4, y: start.y + 24)
        }
    }

    private func arrow(from a: CGPoint, to b: CGPoint, color: Color) -> some View {
        Path { p in
            p.move(to: a); p.addLine(to: b)
        }
        .stroke(color, style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [2, 11]))
        .overlay {
            Path { p in
                let angle = atan2(b.y - a.y, b.x - a.x)
                for side in [angle + 2.6, angle - 2.6] {
                    p.move(to: b)
                    p.addLine(to: CGPoint(x: b.x + 15 * cos(side), y: b.y + 15 * sin(side)))
                }
            }
            .stroke(color, style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Darkened screen with the lit areas cut out. Touches go through them.
            dim
                .fill(Ink.graphite.opacity(0.7), style: FillStyle(eoFill: true))
                .contentShape(dim, eoFill: true)
                .onTapGesture { if step.action == nil { next() } }
                .accessibilityHidden(true)

            ZStack(alignment: .topLeading) {
                ring
                guides
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            note
                .frame(width: min(size.width - 40, 340))
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { noteHeight = $0 }
                .position(x: size.width / 2, y: Tour.noteCenter(avoiding: keepClear, noteHeight: noteHeight, in: size))
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: index)
        .accessibilityElement(children: .contain)
        // A hands-on step must leave the lit control reachable.
        .accessibilityAddTraits(step.action == nil ? .isModal : [])
    }

    private var note: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(step.title)
                .font(.title(23, relativeTo: .title2))
                .foregroundStyle(Ink.graphite)
            Text(step.text)
                .font(.hand(19))
                .foregroundStyle(Ink.graphite)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Text("\(index + 1) of \(steps.count)")
                    .font(.hand(16))
                    .foregroundStyle(Ink.pencil)
                Spacer()
                if !isLast {
                    HandButton(title: "Skip", color: Ink.pencil, action: onFinish)
                }
                // If the control to tap isn't on screen, never trap the writer.
                if step.showsNext || hole == nil {
                Button(action: next) {
                    Text(isLast ? "Got it" : "Next")
                        .font(.title(19, relativeTo: .body))
                        .foregroundStyle(Ink.graphite)
                        .padding(.horizontal, 18)
                        .frame(minHeight: 44)
                        .sketchBox(seed: 197, fill: Ink.blush.opacity(0.9))
                }
                .buttonStyle(.plain)
                }
            }
        }
        .padding(18)
        .sketchBox(seed: 196, fill: Ink.paper)
    }

    private func next() {
        if isLast { onFinish() } else { index += 1 }
    }
}

/// Marks one item of a list for the tour.
struct TourSpotIf: ViewModifier {
    let spot: Tour.Spot
    let when: Bool
    func body(content: Content) -> some View {
        if when { content.tourSpot(spot) } else { content }
    }
}
