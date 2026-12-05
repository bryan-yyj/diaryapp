import SwiftUI

/// What the shop's tabs show.
enum ShopFilter: String, CaseIterable, Identifiable {
    case all = "All packs"
    case yours = "Yours"
    case toGet = "To get"
    var id: Self { self }
}

/// Which packs a search and a tab leave on the shelf.
enum ShopShelf {
    static func packs(_ packs: [StickerPack], filter: ShopFilter, search: String, owned: Set<String>) -> [StickerPack] {
        let words = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return packs.filter { pack in
            let usable = StickerPlacements.canUse(pack, owned: owned)
            switch filter {
            case .all: break
            case .yours: if !usable { return false }
            case .toGet: if usable { return false }
            }
            guard !words.isEmpty else { return true }
            let names = [pack.shopName] + pack.stickers.map(\.name) + pack.tapes.map(\.name)
            return names.contains { $0.localizedCaseInsensitiveContains(words) }
        }
    }
}

/// The Sticker Shop: a shelf of featured packs, tabs, a card for each pack, and a page per pack.
/// Previews work offline; purchases stay inside this screen.
struct StickerShopView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(StoreManager.self) private var store
    @AppStorage(Theme.storageKey) private var themeKey = Theme.paper.rawValue

    /// Called by "Use stickers": closes the shop and returns to the decoration tray.
    var onUse: () -> Void

    @State private var opened: StickerPack?
    @State private var filter = ShopFilter.all
    @State private var search = ""

    private var listed: [StickerPack] {
        ShopShelf.packs(StickerCatalog.released, filter: filter, search: search, owned: store.owned)
    }

    var body: some View {
        NavigationStack {
            shop
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(item: $opened) { PackPage(pack: $0, onUse: onUse) }
        }
        .id(themeKey)
        .presentationBackground(Ink.paper)
        .task { if store.loadState != .loaded { await store.loadProducts() } }
        .onDisappear { store.clearNotice() }
    }

    private var shop: some View {
        ZStack {
            PaperBackground()
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        searchBar
                        if search.isEmpty { featured }
                        tabs
                        if listed.isEmpty {
                            Text(search.isEmpty ? "Nothing here yet." : "No stickers by that name.")
                                .font(.hand(19))
                                .foregroundStyle(Ink.pencil)
                        }
                        ForEach(listed) { packCard($0) }
                        HandButton(title: store.isRestoring ? "Restoring…" : "Restore purchases") {
                            Task { await store.restore() }
                        }
                        .disabled(store.isRestoring)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.immediately)
                .safeAreaInset(edge: .bottom, spacing: 0) { ShopNotice() }
            }
        }
    }

    // MARK: Header and search

    private var header: some View {
        ZStack {
            VStack(spacing: 0) {
                Text("Sticker shop")
                    .font(.title(26, relativeTo: .title2))
                    .foregroundStyle(Ink.graphite)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Swoosh()
                    .stroke(Ink.lavenderDeep.opacity(0.75), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .frame(width: 110, height: 8)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 70)
            HStack {
                Spacer()
                HandButton(title: "Done", color: Ink.tomato) { dismiss() }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 18)
        .padding(.bottom, 8)
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Magnifier()
                .stroke(Ink.graphite, style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
                .frame(width: 18, height: 18)
                .accessibilityHidden(true)
            TextField("", text: $search, prompt: Text("Search stickers…").foregroundStyle(Ink.pencil))
                .font(.hand(19))
                .foregroundStyle(Ink.graphite)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .accessibilityLabel("Search stickers")
            if !search.isEmpty {
                HandButton(title: "×") { search = "" }
                    .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 50)
        .sketchBox(seed: 81, fill: Ink.paperDeep)
    }

    // MARK: Featured

    private var featured: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Take a peek")
                    .font(.title(22, relativeTo: .title3))
                    .foregroundStyle(Ink.graphite)
                Spacer()
                HandButton(title: "View all", color: Ink.tomato) { filter = .all }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(StickerCatalog.released.filter { !$0.isFree }) { featuredCard($0) }
                }
                .padding(.horizontal, 2)
                .padding(.bottom, 6)
            }
        }
    }

    /// A tall card with one sticker poking out of the top.
    private func featuredCard(_ pack: StickerPack) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { opened = pack } label: {
                VStack(alignment: .leading, spacing: 4) {
                    StickerArt(assetID: pack.coverID)
                        .frame(width: 96, height: 96)
                        .frame(maxWidth: .infinity)
                    Text(pack.name)
                        .font(.title(18, relativeTo: .headline))
                        .foregroundStyle(Ink.graphite)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2, reservesSpace: true)
                        .minimumScaleFactor(0.8)
                    Text("\(pack.stickers.count) stickers")
                        .font(.hand(15, relativeTo: .footnote))
                        .foregroundStyle(Ink.graphite)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Look inside \(pack.shopName), \(pack.stickers.count) stickers")
            HStack {
                Spacer()
                PackButton(pack: pack, onUse: onUse)
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .frame(width: 156)
        .background(alignment: .bottom) {
            // The card starts below the top of the art.
            Color.clear
                .sketchBox(seed: 110 + pack.id.count, fill: pack.tint.opacity(0.55))
                .padding(.top, 34)
                .accessibilityHidden(true)
        }
    }

    // MARK: Tabs

    private var tabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 20) {
                ForEach(ShopFilter.allCases) { choice in
                    Button { filter = choice } label: {
                        Text(choice.rawValue)
                            .font(filter == choice ? .title(19, relativeTo: .headline) : .hand(19))
                            .foregroundStyle(filter == choice ? Ink.graphite : Ink.pencil)
                            .frame(minHeight: 44)
                            .background(alignment: .bottom) {
                                if filter == choice {
                                    Swoosh()
                                        .stroke(Ink.marigold, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                        .frame(height: 7)
                                        .accessibilityHidden(true)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(filter == choice ? .isSelected : [])
                }
            }
        }
    }

    // MARK: Pack cards

    /// A row of the pack's stickers, then its name and the button.
    private func packCard(_ pack: StickerPack) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(pack.stickers) { sticker in
                        StickerArt(assetID: sticker.id)
                            .frame(width: 70, height: 70)
                    }
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
                .onTapGesture { opened = pack }
            }
            .accessibilityHidden(true)
            if !pack.tapes.isEmpty { tapeRow(pack) }
            HStack(alignment: .center, spacing: 10) {
                Button { opened = pack } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(pack.shopName)
                            .font(.title(19, relativeTo: .headline))
                            .foregroundStyle(Ink.graphite)
                            .multilineTextAlignment(.leading)
                        Text(pack.contents)
                            .font(.hand(15, relativeTo: .footnote))
                            .foregroundStyle(Ink.graphite)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows everything in the pack")
                PackButton(pack: pack, onUse: onUse)
            }
        }
        .padding(14)
        .sketchBox(seed: 100 + pack.id.count, fill: pack.tint.opacity(0.35))
    }

    /// A taste of the pack's washi tape: up to three short strips, drawn small to keep the card low.
    private func tapeRow(_ pack: StickerPack) -> some View {
        let scale: CGFloat = 0.65
        let length: CGFloat = 128
        return HStack(spacing: 8) {
            ForEach(pack.tapes.prefix(3)) { tape in
                TapeSwatch(assetID: tape.id, length: length)
                    .scaleEffect(scale)
                    .frame(width: (length + 8) * scale, height: (TapeArt.width + 10) * scale)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { opened = pack }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Washi tape: \(pack.tapes.prefix(3).map(\.name).joined(separator: ", "))")
    }
}

// MARK: - One pack

/// Everything in one pack: a header card, one wide button, then every sticker.
private struct PackPage: View {
    @Environment(\.dismiss) private var dismiss
    let pack: StickerPack
    let onUse: () -> Void

    /// Stickers being tried on the sample page. Never saved.
    @State private var trial: [PlacedSticker] = []
    @State private var showCredit = false

    var body: some View {
        ZStack {
            PaperBackground()
            VStack(spacing: 0) {
                topBar
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        headerCard
                        PackButton(pack: pack, wide: true, onUse: onUse)
                        Text("In this pack")
                            .font(.title(21, relativeTo: .title3))
                            .foregroundStyle(Ink.graphite)
                        if trial.isEmpty {
                            Text("Tap a sticker to try it on a sample page.")
                                .font(.hand(17))
                                .foregroundStyle(Ink.pencil)
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 18) {
                            ForEach(pack.stickers) { sticker in
                                Button { tryOn(sticker) } label: {
                                    StickerArt(assetID: sticker.id)
                                        .frame(width: 84, height: 84)
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Try \(sticker.name)")
                            }
                        }
                        if !pack.tapes.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(pack.tapes) { TapeSwatch(assetID: $0.id, length: 96) }
                            }
                            .frame(maxWidth: .infinity)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(pack.tapes.map(\.name).joined(separator: ", "))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .padding(.bottom, 24)
                }
                // The sample page stays in view while more stickers are picked.
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    VStack(spacing: 0) {
                        ShopNotice()
                        if !trial.isEmpty { samplePage }
                    }
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .alert(pack.shopName, isPresented: $showCredit) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(pack.credit ?? "Drawn for Paper Trail.")
        }
    }

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Text("←")
                    .font(.hand(30))
                    .foregroundStyle(Ink.graphite)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to the shop")
            Spacer()
            Button { showCredit = true } label: {
                Text("i")
                    .font(.title(18))
                    .foregroundStyle(Ink.graphite)
                    .frame(width: 30, height: 30)
                    .background {
                        SketchCircle(seed: 41, wobble: 0.5)
                            .stroke(Ink.graphite.opacity(0.8), lineWidth: 1.5)
                            .accessibilityHidden(true)
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Who drew these")
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
    }

    /// The cover on a tile with the facts beside it. The tile is as tall as the words,
    /// with the same margin all round, so the two line up whatever the pack's text length.
    private var headerCard: some View {
        HStack(alignment: .center, spacing: 14) {
            StickerArt(assetID: pack.coverID)
                .frame(width: 88, height: 88)
                .frame(width: 112)
                .frame(minHeight: 128, maxHeight: .infinity)
                .sketchBox(seed: 120, fill: pack.tint.opacity(0.7))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(pack.shopName)
                    .font(.title(21, relativeTo: .title3))
                    .foregroundStyle(Ink.graphite)
                    // Wrap a long name instead of cutting it off.
                    .fixedSize(horizontal: false, vertical: true)
                Text(pack.contents)
                    .font(.hand(16, relativeTo: .footnote))
                    .foregroundStyle(Ink.graphite)
                Text(pack.blurb)
                    .font(.hand(16, relativeTo: .footnote))
                    .foregroundStyle(Ink.pencil)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // As tall as the words need, no taller.
        .fixedSize(horizontal: false, vertical: true)
        .padding(14)
        .sketchBox(seed: 121, fill: Ink.paperDeep)
    }

    private var samplePage: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 14) {
                Wash(seed: 52).fill(Ink.lavender.opacity(0.55))
                    .frame(width: 110, height: 84)
                    .overlay { SketchRect(seed: 53).stroke(Ink.graphite.opacity(0.7), lineWidth: 1.4) }
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(0..<3, id: \.self) { i in
                        Squiggle().stroke(Ink.pencil.opacity(0.6), lineWidth: 1.4).frame(height: 8)
                            .frame(maxWidth: i == 2 ? 70 : .infinity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 92, alignment: .top)
            .overlay {
                StickerLayer(stickers: trial, size: 44,
                             onMove: { id, x, y in
                                 if let i = trial.firstIndex(where: { $0.id == id }) { trial[i].x = x; trial[i].y = y }
                             },
                             onRemove: { id in trial.removeAll { $0.id == id } })
            }
            HStack {
                Text("Just a sample. Nothing is bought yet.")
                    .font(.hand(15, relativeTo: .footnote))
                    .foregroundStyle(Ink.pencil)
                Spacer()
                HandButton(title: "Clear", color: Ink.tomato) { trial = [] }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .sketchBox(seed: 97, fill: Ink.paperDeep)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
    }

    private func tryOn(_ sticker: Sticker) {
        // The sample page is much shorter than a real one, so cascade across its width.
        let n = trial.count
        trial.append(PlacedSticker(assetID: sticker.id, x: 0.12 + 0.19 * Double(n % 5), y: 0.08 + 0.07 * Double((n / 5 + n) % 3)))
    }
}

// MARK: - Shared pieces

/// Buy, use, or whatever the store is doing: a small pill on a card, or the wide button on a pack's page.
private struct PackButton: View {
    @Environment(StoreManager.self) private var store
    let pack: StickerPack
    var wide = false
    let onUse: () -> Void

    var body: some View {
        if store.canUse(pack) {
            pill(wide ? "Use stickers" : "Use", fill: Ink.sage,
                 label: "Use \(pack.shopName), \(pack.isFree ? "included for everyone" : "owned")", action: onUse)
        } else if store.isPending(pack) {
            waiting(wide ? "Waiting for approval…" : "Waiting…")
        } else if let price = store.displayPrice(pack) {
            let busy = store.busyProductID == pack.productID
            pill(busy ? "Waiting…" : wide ? "Buy pack · \(price)" : price, fill: Ink.marigold,
                 label: "Buy \(pack.shopName) for \(price), one-time purchase") {
                Task { await store.purchase(pack) }
            }
            .disabled(store.busyProductID != nil || store.isRestoring)
        } else if store.loadState == .loading || store.loadState == .idle {
            waiting("Loading…")
        } else {
            pill(wide ? "Price unavailable. Try again" : "Try again", fill: Ink.blush,
                 label: "Price unavailable. Try again") {
                Task { await store.loadProducts() }
            }
        }
    }

    private func pill(_ title: String, fill: Color, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(wide ? .title(20, relativeTo: .title3) : .title(16, relativeTo: .body))
                .foregroundStyle(Ink.graphite)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 14)
                .frame(maxWidth: wide ? .infinity : nil, minHeight: wide ? 54 : 44)
                .background {
                    ZStack {
                        SketchRect(seed: 62, wobble: 1.4).fill(Ink.paper)
                        SketchRect(seed: 62, wobble: 1.4).fill(fill.opacity(0.75))
                        SketchRect(seed: 62, wobble: 1.4).stroke(Ink.graphite.opacity(0.75), lineWidth: 1.4)
                    }
                    .padding(.vertical, wide ? 0 : 4)
                    .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func waiting(_ title: String) -> some View {
        Text(title)
            .font(.hand(17))
            .foregroundStyle(Ink.pencil)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: 44)
    }
}

/// What the store has to say, kept in view whichever button was tapped.
private struct ShopNotice: View {
    @Environment(StoreManager.self) private var store

    var body: some View {
        if let notice = store.notice {
            Text(notice)
                .font(.hand(17))
                .foregroundStyle(Ink.graphite)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .sketchBox(seed: 63, fill: Ink.paperDeep)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }
}

private struct Magnifier: Shape {
    func path(in r: CGRect) -> Path {
        var path = Path()
        path.addEllipse(in: CGRect(x: r.minX, y: r.minY, width: r.width * 0.7, height: r.height * 0.7))
        path.move(to: CGPoint(x: r.minX + r.width * 0.62, y: r.minY + r.height * 0.62))
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        return path
    }
}

private extension StickerPack {
    /// The sticker that stands for the whole pack.
    var coverID: String {
        let preferred = "goose.idle"
        return stickers.contains { $0.id == preferred } ? preferred : stickers.first?.id ?? ""
    }

    var tint: Color {
        let colors = [Ink.lavender, Ink.blush, Ink.marigold, Ink.sage]
        let i = StickerCatalog.released.firstIndex { $0.id == id } ?? 0
        return colors[i % colors.count]
    }

    var contents: String {
        let tape = tapes.isEmpty ? "" : " · \(tapes.count) tape\(tapes.count == 1 ? "" : "s")"
        return "\(stickers.count) stickers\(tape)\(isFree ? " · Free" : "")"
    }
}
