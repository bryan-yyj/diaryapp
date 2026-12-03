import Foundation

struct Sticker: Identifiable, Hashable {
    /// Stable asset ID: `<pack id>.<name>`. Saved in placements, so never rename one once shipped.
    let id: String
    /// Spoken by VoiceOver.
    let name: String
}

/// A washi tape design: a repeating tile, placed as straight strips of any length.
struct TapeDesign: Identifiable, Hashable {
    /// Stable asset ID: `tape.<pack id>.<name>`, also the bundled tile's file name.
    let id: String
    let name: String
}

struct StickerPack: Identifiable, Hashable {
    let id: String
    let name: String
    let blurb: String
    /// App Store product ID of the one-time purchase. `nil` means free for everyone.
    let productID: String?
    let stickers: [Sticker]
    /// Packs not released yet stay in the catalog (so IDs are reserved) but are not shown.
    let released: Bool
    /// In-app credit line, from `docs/day-notes-sticker-packs-and-licenses.md`.
    let credit: String?
    let sourceURL: URL?
    /// Names of the bundled license texts (.txt in `Resources/Licenses`).
    var licenseFiles: [String] = []
    /// Washi tape designs that come with the pack.
    var tapes: [TapeDesign] = []

    var isFree: Bool { productID == nil }

    /// The name where it is being bought: says what a paid pack is. Tray tabs use the short `name`.
    var shopName: String { isFree ? name : "\(name) sticker pack" }
}

/// Every pack the app knows about. Artwork is drawn or bundled locally, so the whole shop
/// previews offline; only prices and purchases need the App Store.
enum StickerCatalog {
    static let productPrefix = "com.example.daynotes.stickers."

    static let starter = StickerPack(
        id: "starter",
        name: "Starter sheet",
        blurb: "A few stars, a paper plane and washi tape to get you started.",
        productID: nil,
        stickers: [
            Sticker(id: "starter.star.marigold", name: "Yellow star"),
            Sticker(id: "starter.star.blush", name: "Pink star"),
            Sticker(id: "starter.star.lavender", name: "Soft star"),
            Sticker(id: "starter.plane", name: "Paper plane"),
            Sticker(id: "starter.washi.lavender", name: "Soft washi tape"),
            Sticker(id: "starter.washi.blush", name: "Pink washi tape")
        ],
        released: true, credit: nil, sourceURL: nil,
        tapes: [TapeDesign(id: "tape.starter.stars", name: "Starry tape"), TapeDesign(id: "tape.starter.checks", name: "Checked tape"), TapeDesign(id: "tape.starter.stripes", name: "Striped tape")]
    )

    /// First paid pack: Duckhive's goose poses plus original Day Notes captions.
    static let goose = StickerPack(
        id: "goose",
        name: "Goose behaviour",
        blurb: "Loud, chaotic and a little bit soft. A goose, and captions for the days that need them.",
        productID: productPrefix + "goose",
        stickers: [
            Sticker(id: "goose.honk", name: "Honk caption"),
            Sticker(id: "goose.smallwin", name: "Small win caption"),
            Sticker(id: "goose.chaos", name: "Chaos day caption"),
            Sticker(id: "goose.softday", name: "Soft day caption")
        ] + bundled("goose", ["idle", "blink", "walk", "stride", "run", "dash", "flap", "flapup", "flapdown"], noun: "goose"),
        released: true,
        credit: "Cobra-Chicken — Duckhive (CC0)",
        sourceURL: URL(string: "https://duckhive.itch.io/goose"),
        licenseFiles: ["Goose-LICENSE-statement"],
        tapes: [TapeDesign(id: "tape.goose.dots", name: "Goose dot tape"),
                TapeDesign(id: "tape.goose.footprints", name: "Goose footprint tape")]
    )

    static let cozyShops = StickerPack(
        id: "cozy-shops",
        name: "Cozy shops",
        blurb: "Bakery treats, old books, coffee and flowers from little corner shops.",
        productID: productPrefix + "cozy-shops",
        stickers: bundled("cozy-shops", [
            "latte-cup-saucer", "teapot", "espresso-machine", "tray-of-croissants", "fruit-tart", "cupcake-stand",
            "baguette-basket", "egg-basket", "stone-baking-oven", "stack-of-novels", "closed-journal", "typewriter",
            "upholstered-reading-chair", "globe", "tulip-bucket", "bouquet-in-paper", "flower-wreath", "watering-can"
        ]),
        released: true,
        credit: "Cozy Shops — PtDesigns (CC0)",
        sourceURL: URL(string: "https://ptdesigns.itch.io/cozy-shops-pixel-art-props-tiles"),
        licenseFiles: ["CozyShops-CornerBakery-LICENSE", "CozyShops-LittleBookshop-LICENSE",
                       "CozyShops-NeighborhoodCafe-LICENSE", "CozyShops-FlowerShop-LICENSE"],
        tapes: [TapeDesign(id: "tape.cozy-shops.gingham", name: "Gingham tape"),
                TapeDesign(id: "tape.cozy-shops.awning", name: "Awning tape"),
                TapeDesign(id: "tape.cozy-shops.sprigs", name: "Leaf sprig tape")]
    )

    static let oreoDoodle = StickerPack(
        id: "oreo-doodle",
        name: "Oreo doodle",
        blurb: "Wobbly hand-drawn pets, hearts, flowers and night skies.",
        productID: productPrefix + "oreo-doodle",
        stickers: bundled("oreo-doodle", [
            "cat", "dog", "rabbit", "paw-print", "heart", "sparkle-heart", "love-letter", "star", "shooting-star",
            "sun", "moon-stars", "snowflake", "flower", "daisy", "tulip", "butterfly", "cupcake", "balloons"
        ]),
        released: true,
        credit: "Oreo Doodle Icons — Nicole Tang (MIT)",
        sourceURL: URL(string: "https://github.com/oreo-design/doodle-icons"),
        licenseFiles: ["OreoDoodle-LICENSE"],
        tapes: [TapeDesign(id: "tape.oreo-doodle.hearts", name: "Heart tape"),
                TapeDesign(id: "tape.oreo-doodle.night", name: "Night sky tape"),
                TapeDesign(id: "tape.oreo-doodle.daisies", name: "Daisy tape")]
    )

    static let deskDaydreams = StickerPack(
        id: "desk-daydreams",
        name: "Desk daydreams",
        blurb: "Bright little things from a desk where homework sometimes happens.",
        productID: productPrefix + "desk-daydreams",
        stickers: bundled("desk-daydreams", [
            "coffee-break", "creative-pencil", "task-notebook", "weekly-planner", "idea-bulb", "desk-clock",
            "focus-laptop", "focus-audio-headphones", "focus-session-pomodoro", "office-plant", "inbox-tray",
            "meeting-notes", "desk-booking-pin", "quiet-booth", "shared-whiteboard", "team-recognition-ribbon",
            "kudos-wall-cards", "workshop-material-kit"
        ]),
        released: true,
        credit: "Desk Daydreams — AssetPolish (CC0)",
        sourceURL: URL(string: "https://www.assetpolish.com/assets/colour-work/"),
        licenseFiles: ["DeskDaydreams-LICENSE"],
        tapes: [TapeDesign(id: "tape.desk-daydreams.grid", name: "Grid paper tape"),
                TapeDesign(id: "tape.desk-daydreams.notes", name: "Note paper tape"),
                TapeDesign(id: "tape.desk-daydreams.confetti", name: "Confetti tape")]
    )

    static let superCuteCafe = StickerPack(
        id: "super-cute-cafe",
        name: "Super cute cafe",
        blurb: "Tiny pixel drinks, donuts, cakes and sweets.",
        productID: productPrefix + "super-cute-cafe",
        stickers: bundled("super-cute-cafe", [
            "coffee", "drink-blue", "drink-choco2", "teabag", "donut", "donut4", "cake-blue", "square-grape", "cupcake",
            "cookie", "toast-empty", "jam-macha", "apple", "banana", "watermelon", "box-watermelon", "candy-blue",
            "lollipop-blue"
        ]),
        released: true,
        credit: "Super Cute Cafe Icons 16px — Myuxen (CC0)",
        sourceURL: URL(string: "https://myuxen.itch.io/cute-caffee-icons"),
        licenseFiles: ["SuperCuteCafe-LICENSE"],
        tapes: [TapeDesign(id: "tape.super-cute-cafe.sprinkles", name: "Sprinkles tape"),
                TapeDesign(id: "tape.super-cute-cafe.cherries", name: "Cherry tape"),
                TapeDesign(id: "tape.super-cute-cafe.drizzle", name: "Drizzle tape")]
    )

    static let all: [StickerPack] = [starter, goose, cozyShops, oreoDoodle, deskDaydreams, superCuteCafe]
    static var released: [StickerPack] { all.filter(\.released) }

    /// Product IDs to ask the App Store about (released paid packs only).
    static var productIDs: [String] { released.compactMap(\.productID) }

    static func pack(id: String) -> StickerPack? { all.first { $0.id == id } }

    static func pack(containing assetID: String) -> StickerPack? {
        all.first { $0.stickers.contains { $0.id == assetID } }
    }

    static func tape(_ assetID: String) -> TapeDesign? {
        all.lazy.flatMap(\.tapes).first { $0.id == assetID }
    }

    static func pack(containingTape assetID: String) -> StickerPack? {
        all.first { $0.tapes.contains { $0.id == assetID } }
    }

    static func sticker(_ assetID: String) -> Sticker? {
        all.lazy.flatMap(\.stickers).first { $0.id == assetID }
    }

    /// Stickers whose artwork is a bundled PNG named after the asset ID.
    private static func bundled(_ pack: String, _ names: [String], noun: String? = nil) -> [Sticker] {
        names.map { name in
            let words = name.trimmingCharacters(in: .decimalDigits).replacingOccurrences(of: "-", with: " ")
            let label = noun.map { "\($0) \(words)" } ?? words
            return Sticker(id: "\(pack).\(name)", name: label.prefix(1).uppercased() + label.dropFirst())
        }
    }
}
