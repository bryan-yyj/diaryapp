import SwiftUI

/// Whether to warn before an entry is submitted.
enum SubmitNotice {
    static let skipKey = "skipSubmitNotice"
    static func shouldShow(skipped: Bool) -> Bool { !skipped }
}

/// "Once it's in, it stays." Shown over the editor when Save entry is tapped.
struct SubmitNoticeView: View {
    /// The writer acknowledged; the flag is whether to stop showing this.
    let onAcknowledge: (Bool) -> Void
    let onBack: () -> Void
    @State private var dontShowAgain = false

    var body: some View {
        ZStack {
            Ink.graphite.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture(perform: onBack)
                .accessibilityHidden(true)

            VStack(spacing: 14) {
                Text("Once it's in, it stays")
                    .font(.title(24, relativeTo: .title2))
                    .foregroundStyle(Ink.graphite)
                    .multilineTextAlignment(.center)
                Text("After you submit, you can't edit this entry.")
                    .font(.hand(19))
                    .foregroundStyle(Ink.graphite)
                    .multilineTextAlignment(.center)

                Button { dontShowAgain.toggle() } label: {
                    HStack(spacing: 10) {
                        ZStack {
                            SketchRect(seed: 150, wobble: 1).stroke(Ink.graphite, lineWidth: 1.6)
                            if dontShowAgain {
                                Path { p in
                                    p.move(to: CGPoint(x: 5, y: 13))
                                    p.addLine(to: CGPoint(x: 11, y: 19))
                                    p.addLine(to: CGPoint(x: 23, y: 3))
                                }
                                .stroke(Ink.tomato, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                            }
                        }
                        .frame(width: 24, height: 24)
                        Text("Don't show again")
                            .font(.hand(18))
                            .foregroundStyle(Ink.graphite)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Don't show again")
                .accessibilityAddTraits(dontShowAgain ? .isSelected : [])

                Button { onAcknowledge(dontShowAgain) } label: {
                    Text("I acknowledge")
                        .font(.title(20, relativeTo: .title3))
                        .foregroundStyle(Ink.graphite)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .sketchBox(seed: 151, fill: Ink.blush.opacity(0.9))
                }
                .buttonStyle(.plain)

                HandButton(title: "Keep writing", color: Ink.pencil, action: onBack)
            }
            .padding(22)
            .frame(maxWidth: 320)
            .sketchBox(seed: 152, fill: Ink.paper)
            .padding(24)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
    }
}
