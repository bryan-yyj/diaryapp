import CoreGraphics
import Foundation
import SwiftData

enum PlaceResult: Equatable {
    case placed
    case unknownSticker
    /// The pack is paid and not owned (or its purchase was refunded).
    case notOwned
}

/// A sticker as it sits on a page while being edited. See `StickerPlacement` for the units.
struct PlacedSticker: Identifiable, Equatable, Codable {
    var id = UUID()
    var assetID: String
    var x: Double
    var y: Double
}

/// Rules for putting stickers on entries. Plain functions so they can be tested without UI.
enum StickerPlacements {
    /// Free packs are always usable; paid packs need their product in `owned`.
    static func canUse(_ pack: StickerPack, owned: Set<String>) -> Bool {
        guard let productID = pack.productID else { return true }
        return owned.contains(productID)
    }

    static func canUse(_ assetID: String, owned: Set<String>) -> Bool {
        guard let pack = StickerCatalog.pack(containing: assetID) else { return false }
        return canUse(pack, owned: owned)
    }

    // MARK: Positions

    /// Keeps a sticker's center on the page. `maxY` is the page height in page widths.
    static func clamp(x: Double, y: Double, maxY: Double = .greatestFiniteMagnitude) -> (x: Double, y: Double) {
        let safeX = x.isFinite ? x : 0.5
        let safeY = y.isFinite ? y : 0.5
        return (min(max(safeX, 0), 1), min(max(safeY, 0), max(maxY, 0)))
    }

    /// Where a tapped (not dragged) sticker lands: a loose cascade, so taps don't stack exactly.
    static func defaultSpot(count: Int) -> (x: Double, y: Double) {
        (0.2 + 0.15 * Double(count % 5), 0.3 + 0.13 * Double((count / 5 + count) % 4))
    }

    /// How far above the fingertip a dragged sticker floats, so the finger doesn't hide it.
    static let dragLift: CGFloat = 44

    /// Where a sticker pulled out of the collection lands, or nil if it was let go back over the
    /// collection. `finger` and `page` share a coordinate space; `trayTop` is the collection's edge.
    static func dropPosition(finger: CGPoint, page: CGRect, trayTop: CGFloat) -> (x: Double, y: Double)? {
        let point = CGPoint(x: finger.x, y: finger.y - dragLift)
        guard page.width > 0, point.y < trayTop else { return nil }
        return clamp(x: Double((point.x - page.minX) / page.width),
                     y: Double((point.y - page.minY) / page.width))
    }

    /// A held sticker is over the bin once it reaches the collection. `lift` is how far above
    /// the finger the sticker is drawn.
    static func isOverBin(finger: CGPoint, trayTop: CGFloat, lift: CGFloat = 0) -> Bool {
        finger.y - lift >= trayTop
    }

    // MARK: Storage

    @discardableResult
    static func add(_ sticker: PlacedSticker, to entry: Entry, owned: Set<String>,
                    context: ModelContext) -> PlaceResult {
        guard StickerCatalog.sticker(sticker.assetID) != nil else { return .unknownSticker }
        guard canUse(sticker.assetID, owned: owned) else { return .notOwned }
        let p = clamp(x: sticker.x, y: sticker.y)
        context.insert(StickerPlacement(id: sticker.id, entryID: entry.id, assetID: sticker.assetID, x: p.x, y: p.y))
        try? context.save()
        return .placed
    }

    /// Called when an entry is deleted so no orphan placements are left behind.
    static func removeAll(entryID: UUID, context: ModelContext) {
        for p in placements(for: entryID, context: context) { context.delete(p) }
        try? context.save()
    }

    static func placements(for entryID: UUID, context: ModelContext) -> [StickerPlacement] {
        let descriptor = FetchDescriptor<StickerPlacement>(predicate: #Predicate { $0.entryID == entryID })
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Stored placements as page stickers, oldest first (so newer ones draw on top).
    static func page(_ placements: [StickerPlacement]) -> [PlacedSticker] {
        placements.sorted { $0.placedAt < $1.placedAt }
            .map { PlacedSticker(id: $0.id, assetID: $0.assetID, x: $0.x, y: $0.y) }
    }

    /// Writes the draft once, when the entry is submitted. Saved entries are never edited.
    static func save(_ draft: [PlacedSticker], for entry: Entry, owned: Set<String>, context: ModelContext) {
        for sticker in draft { add(sticker, to: entry, owned: owned, context: context) }
    }
}
