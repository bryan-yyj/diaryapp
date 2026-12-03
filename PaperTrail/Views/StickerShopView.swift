import SwiftUI

/// The Sticker Shop: previews work offline, purchases stay inside this screen.
struct StickerShopView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(StoreManager.self) private var store
    @AppStorage(Theme.storageKey) private var themeKey = Theme.paper.rawValue

    /// Called by "Use stickers": closes the shop and returns to the decoration tray.
    var onUse: () -> Void

    /// Stickers being tried on the sample page. Never saved.
    @State private var trial: [PlacedSticker] = []
    /// Packs whose whole collection is spread out.
    @State private var showing: Set<String> = []

    var body: some View {
        content
            .id(themeKey)
            .presentationBackground(Ink.paper)
            .task { if store.loadState != .loaded { await store.loadProducts() } }
            .onDisappear { store.clearNotice() }
    }

    private var content: some View {
        ZStack {
            PaperBackground()
            VStack(spacing: 0) {
                // Header and sample page stay put, so trying a sticker from any pack is visible.
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Sticker shop")
                                .font(.title(32, relativeTo: .title))
                                .foregroundStyle(Ink.graphite)
                            Swoosh()
                                .stroke(Ink.lavenderDeep.opacity(0.75), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                                .frame(width: 130, height: 10)
                                .accessibilityHidden(true)
                        }
                        Spacer()
                        HandButton(title: "Done", color: Ink.tomato) { dismiss() }
                    }

                    samplePage
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 10)

                ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(StickerCatalog.released) { pack in
                        packCard(pack)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HandButton(title: store.isRestoring ? "Restoring…" : "Restore purchases") {
                            Task { await store.restore() }
                        }
                        .disabled(store.isRestoring)
                        if let notice = store.notice {
                            Text(notice)
                                .font(.hand(17))
                                .foregroundStyle(Ink.graphite)
                                .accessibilityAddTraits(.updatesFrequently)
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
                }
            }
        }
    }

    // MARK: Sample page

    private var samplePage: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 14) {
                Wash(seed: 52).fill(Ink.lavender.opacity(0.55))
                    .frame(width: 130, height: 100)
                    .overlay { SketchRect(seed: 53).stroke(Ink.graphite.opacity(0.7), lineWidth: 1.4) }
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(0..<3, id: \.self) { i in
                        Squiggle().stroke(Ink.pencil.opacity(0.6), lineWidth: 1.4).frame(height: 8)
                            .frame(maxWidth: i == 2 ? 70 : .infinity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 140, alignment: .top)
            .overlay {
                StickerLayer(stickers: trial, size: 44,
                             onMove: { id, x, y in
                                 if let i = trial.firstIndex(where: { $0.id == id }) { trial[i].x = x; trial[i].y = y }
                             },
                             onRemove: { id in trial.removeAll { $0.id == id } })
            }
            HStack {
                Text(trial.isEmpty ? "Tap a sticker below to try it on a sample page." : "Just a sample. Nothing is bought yet.")
                    .font(.hand(16))
                    .foregroundStyle(Ink.pencil)
                Spacer()
                if !trial.isEmpty {
                    HandButton(title: "Clear", color: Ink.tomato) { trial = [] }
                }
            }
        }
        .padding(14)
        .sketchBox(seed: 97, fill: Ink.paperDeep)
        .accessibilityElement(children: .contain)
    }

    // MARK: Packs

    private func packCard(_ pack: StickerPack) -> some View {
        let usable = store.canUse(pack)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(pack.shopName)
                        .font(.title(21, relativeTo: .title3))
                        .foregroundStyle(Ink.graphite)
                    Text("\(pack.stickers.count) stickers\(pack.tapes.isEmpty ? "" : " · \(pack.tapes.count) tape\(pack.tapes.count == 1 ? "" : "s")") · \(pack.isFree ? "Free" : "One-time purchase")")
                        .font(.hand(16, relativeTo: .footnote))
                        .foregroundStyle(Ink.pencil)
                }
                Spacer()
                if usable {
                    ownedBadge(pack)
                }
            }

            Text(pack.blurb)
                .font(.hand(17))
                .foregroundStyle(Ink.graphite)

            if showing.contains(pack.id) {
                // Every sticker in the pack at once.
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 60), spacing: 8)], spacing: 8) {
                    ForEach(pack.stickers) { preview($0) }
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(pack.stickers) { preview($0) }
                    }
                }
            }

            if !pack.tapes.isEmpty {
                HStack(spacing: 4) {
                    ForEach(pack.tapes) { TapeSwatch(assetID: $0.id, length: 84) }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(pack.tapes.map(\.name).joined(separator: ", "))
            }

            HStack(alignment: .center) {
                if usable {
                    HandButton(title: "Use stickers", color: Ink.tomato) { onUse() }
                } else {
                    buyRow(pack)
                }
                Spacer(minLength: 8)
                collectionButton(pack)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sketchBox(seed: 100 + pack.id.count, fill: Ink.paper)
        .id(pack.id)
    }

    private func preview(_ sticker: Sticker) -> some View {
        Button { tryOn(sticker) } label: {
            StickerArt(assetID: sticker.id)
                .frame(width: 56, height: 56)
                .padding(2)
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Try \(sticker.name)")
    }

    /// Bottom right of the card: spread out the whole pack, or tuck it back in.
    private func collectionButton(_ pack: StickerPack) -> some View {
        let open = showing.contains(pack.id)
        return Button {
            withAnimation(.easeOut(duration: 0.2)) {
                if !showing.insert(pack.id).inserted { showing.remove(pack.id) }
            }
        } label: {
            Text(open ? "Hide collection" : "Show collection")
                .font(.hand(17))
                .underline()
                .foregroundStyle(Ink.graphite)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(open ? "Hide" : "Show") the \(pack.name) collection")
    }

    private func ownedBadge(_ pack: StickerPack) -> some View {
        Text(pack.isFree ? "Included" : "Owned")
            .font(.hand(17))
            .foregroundStyle(Ink.graphite)
            .padding(.horizontal, 10)
            .frame(minHeight: 32)
            .background { Wash(seed: 61).fill(Ink.sage.opacity(0.6)) }
            .accessibilityLabel(pack.isFree ? "Included for everyone" : "Owned")
    }

    @ViewBuilder
    private func buyRow(_ pack: StickerPack) -> some View {
        if store.isPending(pack) {
            Text("Waiting for approval…")
                .font(.hand(18))
                .foregroundStyle(Ink.pencil)
                .frame(minHeight: 44)
        } else if let price = store.displayPrice(pack) {
            let busy = store.busyProductID == pack.productID
            Button {
                Task { await store.purchase(pack) }
            } label: {
                Text(busy ? "Waiting…" : "Buy · \(price)")
                    .font(.hand(20))
                    .foregroundStyle(Ink.graphite)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background { Wash(seed: 62).fill(Ink.marigold.opacity(0.7)) }
            }
            .buttonStyle(.plain)
            .disabled(store.busyProductID != nil || store.isRestoring)
            .accessibilityLabel("Buy \(pack.shopName) for \(price), one-time purchase")
        } else if store.loadState == .loading || store.loadState == .idle {
            Text("Loading price…")
                .font(.hand(18))
                .foregroundStyle(Ink.pencil)
                .frame(minHeight: 44)
        } else {
            HStack {
                Text("Price unavailable.")
                    .font(.hand(18))
                    .foregroundStyle(Ink.pencil)
                HandButton(title: "Try again", color: Ink.tomato) { Task { await store.loadProducts() } }
            }
        }
    }

    private func tryOn(_ sticker: Sticker) {
        // The sample page is much shorter than a real one, so cascade across its width.
        let n = trial.count
        trial.append(PlacedSticker(assetID: sticker.id, x: 0.12 + 0.19 * Double(n % 5), y: 0.1 + 0.12 * Double((n / 5 + n) % 3)))
    }
}
