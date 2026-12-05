import SwiftUI

/// How the writer felt when they saved a page, saddest to happiest.
/// The raw value is stored on the entry, so never renumber these.
enum Mood: Int, CaseIterable, Identifiable {
    case awful = 1, low, okay, good, happy
    var id: Int { rawValue }

    /// Spoken by VoiceOver.
    var name: String {
        switch self {
        case .awful: "Very sad"
        case .low: "Sad"
        case .okay: "Okay"
        case .good: "Good"
        case .happy: "Happy"
        }
    }

    /// 0 for the saddest, 1 for the happiest. Drives both the color and the mouth.
    var warmth: Double { Double(rawValue - Mood.awful.rawValue) / Double(Mood.allCases.count - 1) }

    /// The face for a whole day: the average of its entries' moods, halves rounding happier.
    /// Entries saved without a face don't count.
    static func average(_ values: [Int?]) -> Mood? {
        let picked = values.compactMap { $0.flatMap(Mood.init(rawValue:)) }
        guard !picked.isEmpty else { return nil }
        let mean = Double(picked.map(\.rawValue).reduce(0, +)) / Double(picked.count)
        return Mood(rawValue: Int(mean.rounded()))
    }

    /// One face per day that has any, keyed by `dayKey`.
    static func byDay(_ entries: [Entry]) -> [String: Mood] {
        Dictionary(grouping: entries, by: \.dayKey).compactMapValues { average($0.map(\.mood)) }
    }
}

/// A hand-drawn face: red and frowning when sad, yellow and smiling when happy.
struct MoodFace: View {
    let mood: Mood

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            let warmth = mood.warmth
            ZStack {
                // Red under yellow: the happier the face, the more yellow shows.
                SketchCircle(seed: 130 + mood.rawValue, wobble: 0.6).fill(Ink.paper)
                SketchCircle(seed: 130 + mood.rawValue, wobble: 0.6).fill(Ink.tomato.opacity(0.85))
                SketchCircle(seed: 130 + mood.rawValue, wobble: 0.6).fill(Ink.marigold.opacity(warmth))
                SketchCircle(seed: 130 + mood.rawValue, wobble: 0.6)
                    .stroke(Ink.graphite.opacity(0.85), lineWidth: max(1.2, s * 0.035))
                Path { path in
                    for x in [0.36, 0.64] as [CGFloat] {
                        path.addEllipse(in: CGRect(x: s * (x - 0.05), y: s * 0.34, width: s * 0.1, height: s * 0.12))
                    }
                }
                .fill(Ink.graphite)
                Path { path in
                    // The mouth bends from a frown, through flat, to a smile.
                    let bend = CGFloat(warmth - 0.5) * 0.36
                    let corner = s * (0.68 - bend / 2)
                    path.move(to: CGPoint(x: s * 0.3, y: corner))
                    path.addQuadCurve(to: CGPoint(x: s * 0.7, y: corner),
                                      control: CGPoint(x: s * 0.5, y: s * (0.68 + bend * 1.5)))
                }
                .stroke(Ink.graphite, style: StrokeStyle(lineWidth: max(1.4, s * 0.055), lineCap: .round))
            }
            .frame(width: s, height: s)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .accessibilityHidden(true)
    }
}

/// Five faces above Save entry. Tapping one chooses it; tapping it again takes it back.
/// Choosing is optional, and nothing is saved until Save entry.
struct MoodRow: View {
    @Binding var selected: Mood?

    var body: some View {
        VStack(spacing: 2) {
            Text("How was it?")
                .font(.hand(17))
                .foregroundStyle(Ink.graphite)
            HStack(spacing: 8) {
                ForEach(Mood.allCases) { mood in
                    Button { selected = selected == mood ? nil : mood } label: {
                        MoodFace(mood: mood)
                            .frame(width: 40, height: 40)
                            .frame(width: 50, height: 50)
                            .background {
                                if selected == mood {
                                    SketchCircle(seed: 140, wobble: 1)
                                        .stroke(Ink.lavenderDeep, lineWidth: 2.6)
                                        .accessibilityHidden(true)
                                }
                            }
                            // The rest fade back once one is chosen.
                            .opacity(selected == nil || selected == mood ? 1 : 0.45)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(mood.name)
                    .accessibilityAddTraits(selected == mood ? .isSelected : [])
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }
}
