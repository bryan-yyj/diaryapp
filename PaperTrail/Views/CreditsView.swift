import SwiftUI

/// Settings > Artwork & licenses. Credits, source links and the license text that came with
/// each pack, including the full MIT license for Oreo Doodle Icons.
struct CreditsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Theme.storageKey) private var themeKey = Theme.paper.rawValue
    @State private var open: Set<String> = []

    /// A bundled license text, or nil if the file is missing.
    static func licenseText(_ file: String) -> String? {
        Bundle.main.url(forResource: file, withExtension: "txt")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }

    private static func fullText(_ pack: StickerPack) -> String {
        pack.licenseFiles
            .map { licenseText($0) ?? "A license file is missing from this build." }
            .joined(separator: "\n\n")
    }

    var body: some View {
        content
            .id(themeKey)
            .presentationBackground(Ink.paper)
    }

    private var content: some View {
        ZStack {
            PaperBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Artwork & licenses")
                                .font(.title(28, relativeTo: .title))
                                .foregroundStyle(Ink.graphite)
                            Swoosh()
                                .stroke(Ink.lavenderDeep.opacity(0.75), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                                .frame(width: 130, height: 10)
                                .accessibilityHidden(true)
                        }
                        Spacer()
                        HandButton(title: "Done", color: Ink.tomato) { dismiss() }
                    }

                    ForEach(StickerCatalog.all.filter { $0.credit != nil }) { pack in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(pack.credit ?? "")
                                .font(.hand(19))
                                .foregroundStyle(Ink.graphite)
                            if let url = pack.sourceURL {
                                Link(destination: url) {
                                    Text(url.absoluteString)
                                        .font(.hand(16))
                                        .underline()
                                        .foregroundStyle(Ink.pencil)
                                        .multilineTextAlignment(.leading)
                                        .frame(minHeight: 44, alignment: .leading)
                                }
                            }
                            if !pack.licenseFiles.isEmpty {
                                HandButton(title: open.contains(pack.id) ? "Hide the license" : "Read the license") {
                                    if !open.insert(pack.id).inserted { open.remove(pack.id) }
                                }
                                if open.contains(pack.id) {
                                    Text(Self.fullText(pack))
                                        .font(.hand(15))
                                        .foregroundStyle(Ink.graphite)
                                        .padding(12)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .sketchBox(seed: 110, fill: Ink.paperDeep)
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
        }
    }
}
