import SwiftUI

/// One floating prompt bubble.
struct FloatingBubble: Identifiable {
    let id = UUID()
    let text: String
    let colorIndex: Int
    let slot: Int
    /// Where it likes to drift, as a fraction of the free area below the note box.
    let anchor: CGPoint
    let born: Date
    let phase: Double
    /// Which screen edge it flies in from: 0 left, 1 right, 2 bottom.
    let edge: Int
    var leavingSince: Date?
    var poppedAt: Date?

    var isLive: Bool { leavingSince == nil && poppedAt == nil }
}

enum BubbleField {
    static var colors: [Color] { [
        Ink.lavender.opacity(0.7), Ink.blush.opacity(0.65),
        Ink.marigold.opacity(0.38), Ink.sage.opacity(0.5)
    ] }

    /// Adds `count` new bubbles that fly in from the screen edges and settle in the free area
    /// below the note box. `capacity` is how many fit there; if full, the oldest drift away.
    static func spawn(_ count: Int, into bubbles: inout [FloatingBubble], capacity: Int, now: Date = .now) {
        prune(&bubbles, now: now)

        let overflow = bubbles.filter(\.isLive).count + count - capacity
        if overflow > 0 {
            let oldest = bubbles.indices.filter { bubbles[$0].isLive }
                .sorted { bubbles[$0].born < bubbles[$1].born }
                .prefix(overflow)
            for i in oldest { bubbles[i].leavingSince = now }
        }

        let live = bubbles.filter(\.isLive)
        var free = (0..<capacity).filter { s in !live.contains { $0.slot == s } }.shuffled()
        let texts = Prompts.pick(count, excluding: Set(live.map(\.text)))

        for text in texts {
            guard let slot = free.popLast() else { break }
            // Staggered left and right, spread top to bottom through the free area.
            let anchor = CGPoint(x: slot % 2 == 0 ? 0.30 : 0.70, y: (CGFloat(slot) + 0.5) / CGFloat(capacity))
            bubbles.append(FloatingBubble(
                text: text,
                colorIndex: Int.random(in: 0..<colors.count),
                slot: slot,
                anchor: anchor,
                born: now,
                phase: Double.random(in: 0...(Double.pi * 2)),
                edge: Int.random(in: 0..<3)
            ))
        }
    }

    /// Everything on the page drifts away.
    static func retireAll(_ bubbles: inout [FloatingBubble], now: Date = .now) {
        for i in bubbles.indices where bubbles[i].isLive { bubbles[i].leavingSince = now }
    }

    /// Drops bubbles that have finished leaving or popping.
    static func prune(_ bubbles: inout [FloatingBubble], now: Date = .now) {
        bubbles.removeAll { b in
            if let t = b.leavingSince, now.timeIntervalSince(t) > 0.8 { return true }
            if let t = b.poppedAt, now.timeIntervalSince(t) > 0.5 { return true }
            return false
        }
    }
}

/// The layer of bubbles drifting around the whole page. Only the bubbles take touches.
struct FloatingBubbleLayer: View {
    let bubbles: [FloatingBubble]
    /// The free band (top and bottom, in this layer's coordinates) bubbles drift in.
    let regionTop: CGFloat
    let regionBottom: CGFloat
    let onPop: (FloatingBubble) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func region(in size: CGSize) -> CGRect {
        // Always at least a short band just above the bottom bar, so bubbles never cover the note box.
        let bottom = min(regionBottom, size.height)
        let height = max(70, bottom - regionTop)
        return CGRect(x: 0, y: bottom - height, width: size.width, height: height)
    }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(paused: bubbles.isEmpty)) { timeline in
                ZStack {
                    ForEach(bubbles) { bubble in
                        BubbleView(
                            bubble: bubble,
                            now: timeline.date,
                            size: geo.size,
                            region: region(in: geo.size),
                            still: reduceMotion,
                            onPop: onPop
                        )
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
    }
}

private struct BubbleView: View {
    let bubble: FloatingBubble
    let now: Date
    let size: CGSize
    let region: CGRect
    let still: Bool
    let onPop: (FloatingBubble) -> Void

    private var anchor: CGPoint {
        let a = bubble.anchor
        var y = region.minY + a.y * region.height
        let pad: CGFloat = 56
        if region.height > pad * 2 {
            y = min(max(y, region.minY + pad), region.maxY - pad)
        } else {
            y = region.midY
        }
        return CGPoint(x: region.minX + a.x * region.width, y: y)
    }

    private var position: CGPoint {
        let t = now.timeIntervalSinceReferenceDate
        let age = now.timeIntervalSince(bubble.born)
        let drift = still ? .zero : CGSize(
            width: CGFloat(sin(t * 0.55 + bubble.phase) * 14 + sin(t * 0.21 + bubble.phase * 2) * 8),
            height: CGFloat(cos(t * 0.42 + bubble.phase) * 12)
        )
        let home = CGPoint(x: anchor.x + drift.width, y: anchor.y + drift.height)
        if still { return home }

        // Fly in from the edge, easing out so it settles into drifting.
        let p = min(1, max(0, age / 1.8))
        let eased = CGFloat(1 - pow(1 - p, 3))
        let from: CGPoint
        switch bubble.edge {
        case 0: from = CGPoint(x: -0.4 * size.width, y: anchor.y)
        case 1: from = CGPoint(x: 1.4 * size.width, y: anchor.y)
        default: from = CGPoint(x: anchor.x, y: size.height * 1.15)
        }
        return CGPoint(x: from.x + (home.x - from.x) * eased, y: from.y + (home.y - from.y) * eased)
    }

    private var opacity: Double {
        let age = now.timeIntervalSince(bubble.born)
        var o = still ? min(1, age / 0.4) : min(1, age / 0.5)
        if let t = bubble.leavingSince { o = min(o, max(0, 1 - now.timeIntervalSince(t) / 0.7)) }
        if let t = bubble.poppedAt { o = max(0, 1 - now.timeIntervalSince(t) / 0.28) }
        return o
    }

    private var popProgress: CGFloat {
        guard let t = bubble.poppedAt else { return 0 }
        return CGFloat(min(1, now.timeIntervalSince(t) / 0.3))
    }

    private var tilt: Double {
        still ? 0 : sin(now.timeIntervalSinceReferenceDate * 0.4 + bubble.phase) * 2.2
    }

    var body: some View {
        Button { onPop(bubble) } label: {
            Text(bubble.text)
                .font(.hand(18))
                .foregroundStyle(Ink.graphite)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 170)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 22)
                .background {
                    ZStack {
                        SketchBubble(seed: bubble.slot + 30, tailRight: bubble.slot % 2 == 1)
                            .fill(BubbleField.colors[bubble.colorIndex])
                        SketchBubble(seed: bubble.slot + 30, tailRight: bubble.slot % 2 == 1)
                            .stroke(Ink.graphite.opacity(0.75), lineWidth: 1.5)
                    }
                    .accessibilityHidden(true)
                }
                .overlay {
                    if bubble.poppedAt != nil {
                        Burst(progress: popProgress)
                            .stroke(Ink.lavenderDeep, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .padding(-30)
                            .accessibilityHidden(true)
                    }
                }
        }
        .buttonStyle(.plain)
        .disabled(!bubble.isLive)
        .rotationEffect(.degrees(tilt))
        .scaleEffect(1 + popProgress * 0.3)
        .opacity(opacity)
        .position(position)
        .accessibilityLabel("Writing prompt: \(bubble.text)")
        .accessibilityHint("Pins this question above your note")
    }
}

/// Little ticks flying outward when a bubble pops.
private struct Burst: Shape {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let rx = rect.width / 2, ry = rect.height / 2
        for i in 0..<10 {
            let a = Double(i) / 10 * Double.pi * 2
            let ca = CGFloat(cos(a)), sa = CGFloat(sin(a))
            let inner = 0.62 + progress * 0.2
            let outer = inner + 0.12 + progress * 0.1
            path.move(to: CGPoint(x: c.x + rx * inner * ca, y: c.y + ry * inner * sa))
            path.addLine(to: CGPoint(x: c.x + rx * outer * ca, y: c.y + ry * outer * sa))
        }
        return path
    }
}
