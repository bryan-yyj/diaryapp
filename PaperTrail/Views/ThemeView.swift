import SwiftUI

/// Pick a color theme. Tapping a card previews it live across the whole app.
/// "Keep" commits it; "Cancel" (or swiping the sheet away) brings back the previous one.
struct ThemeView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Theme.storageKey) private var themeKey = Theme.paper.rawValue
    /// The theme in use when this screen opened, restored unless the writer keeps a new one.
    @State private var original = Theme.current
    @State private var kept = false

    var body: some View {
        content
            // Colors come from the theme, so rebuild when it changes.
            .id(themeKey)
            .presentationBackground(Ink.paper)
            .onDisappear { if !kept { Theme.select(original) } }
    }

    private var current: Theme { Theme(rawValue: themeKey) ?? .paper }

    private var content: some View {
        ZStack {
            PaperBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Theme")
                                .font(.title(32, relativeTo: .title))
                                .foregroundStyle(Ink.graphite)
                            Swoosh()
                                .stroke(Ink.lavenderDeep.opacity(0.75), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                                .frame(width: 100, height: 10)
                                .accessibilityHidden(true)
                        }
                        Spacer()
                        HandButton(title: "Cancel", color: Ink.pencil) {
                            Theme.select(original)
                            dismiss()
                        }
                        HandButton(title: "Keep", color: Ink.tomato) {
                            kept = true
                            dismiss()
                        }
                    }

                    ThemePreview()

                    ForEach(Array(Theme.allCases.enumerated()), id: \.element) { index, theme in
                        card(theme, seed: 90 + index)
                    }
                }
                .padding(20)
            }
        }
    }

    private func card(_ theme: Theme, seed: Int) -> some View {
        let p = theme.palette
        let chosen = theme == current
        return Button {
            Theme.select(theme)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(theme.name)
                        .font(.title(20, relativeTo: .title3))
                        .foregroundStyle(p.graphite)
                    Text(theme.blurb)
                        .font(.hand(16, relativeTo: .footnote))
                        .foregroundStyle(p.pencil)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: 8) {
                        ForEach(Array([p.wash, p.marigold, p.tomato, p.sage, p.blush].enumerated()), id: \.offset) { i, color in
                            ZStack {
                                SketchCircle(seed: seed + i, wobble: 0.6).fill(color)
                                SketchCircle(seed: seed + i, wobble: 0.6).stroke(p.graphite.opacity(0.7), lineWidth: 1.2)
                            }
                            .frame(width: 24, height: 24)
                        }
                    }
                    .accessibilityHidden(true)
                }
                Spacer(minLength: 0)
                if chosen {
                    ZStack {
                        SketchCircle(seed: seed + 20, wobble: 0.8).fill(p.marigold)
                        SketchCircle(seed: seed + 20, wobble: 0.8).stroke(p.graphite, lineWidth: 1.5)
                        Path { path in
                            path.move(to: CGPoint(x: 9, y: 18))
                            path.addLine(to: CGPoint(x: 15, y: 24))
                            path.addLine(to: CGPoint(x: 26, y: 11))
                        }
                        .stroke(p.graphite, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    }
                    .frame(width: 36, height: 36)
                    .accessibilityHidden(true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .sketchBox(seed: seed, fill: p.paper, line: p.graphite)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(theme.name) theme. \(theme.blurb)")
        .accessibilityHint("Previews this theme")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// A small slice of the real app, drawn in whatever theme is live.
private struct ThemePreview: View {
    private let days = ["S", "M", "T", "W", "T", "F", "S"]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text("December 2026")
                    .font(.title(20, relativeTo: .title3))
                    .foregroundStyle(Ink.graphite)
                Swoosh()
                    .stroke(Ink.marigold, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .frame(width: 150, height: 7)
            }

            HStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                    Text(d)
                        .font(.hand(16, relativeTo: .footnote))
                        .foregroundStyle(Ink.graphite)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 4)
            .background { Wash(seed: 12).fill(Ink.lavender.opacity(0.6)) }

            HStack(spacing: 0) {
                ForEach(1..<8) { day in
                    VStack(spacing: 1) {
                        Text("\(day)")
                            .font(.title(16, relativeTo: .body))
                            .foregroundStyle(Ink.graphite)
                        SketchCircle(seed: 60 + day, wobble: 0.4)
                            .fill([2, 3, 6].contains(day) ? Ink.graphite : Color.clear)
                            .frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background {
                        if day == 3 {
                            SketchCircle(seed: 23, wobble: 1.1)
                                .stroke(Ink.lavenderDeep, lineWidth: 2)
                                .padding(1)
                        }
                    }
                }
            }

            HStack(alignment: .center, spacing: 10) {
                Text("8:15 AM")
                    .font(.hand(15, relativeTo: .footnote))
                    .foregroundStyle(Ink.graphite)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background { Wash(seed: 15).fill(Ink.marigold.opacity(0.38)) }
                Text("What did this moment feel like?")
                    .font(.hand(15, relativeTo: .footnote))
                    .foregroundStyle(Ink.graphite)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                    .background {
                        ZStack {
                            SketchBubble(seed: 31).fill(Ink.blush.opacity(0.65))
                            SketchBubble(seed: 31).stroke(Ink.graphite.opacity(0.75), lineWidth: 1.3)
                        }
                    }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sketchBox(seed: 95, fill: Ink.paper)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of the app in this theme")
    }
}
