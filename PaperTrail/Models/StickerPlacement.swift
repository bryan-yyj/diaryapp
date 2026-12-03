import Foundation
import SwiftData

/// One sticker stuck on one entry. Kept as its own record (a separate layer) so the entry's
/// note and photo are never touched, and so a placed sticker survives a refund or a reinstall
/// of the pack: only *new* stickers depend on owning the pack.
@Model
final class StickerPlacement {
    @Attribute(.unique) var id: UUID
    var entryID: UUID
    /// Stable asset ID of the sticker (see `StickerCatalog`). Never renamed once shipped.
    var assetID: String
    /// Center of the sticker on the diary page. Both are fractions of the page *width*,
    /// measured from the page's top-left, so a longer note never moves a sticker.
    var x: Double = 0.5
    var y: Double = 0.5
    var placedAt: Date

    init(id: UUID = UUID(), entryID: UUID, assetID: String, x: Double, y: Double, placedAt: Date = .now) {
        self.id = id
        self.entryID = entryID
        self.assetID = assetID
        self.x = x
        self.y = y
        self.placedAt = placedAt
    }
}
