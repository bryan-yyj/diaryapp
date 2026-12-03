import Foundation
import SwiftData

/// One strip of washi tape on one entry: straight, or curved like a drawn line.
/// Coordinates use the same units as stickers: fractions of the diary page's *width*, measured
/// from the page's top-left, so a strip keeps its shape and place when the entry is reopened.
@Model
final class TapePlacement {
    @Attribute(.unique) var id: UUID
    var entryID: UUID
    /// Stable tape design ID (see `StickerCatalog`), e.g. "tape.starter.stars".
    var assetID: String
    var startX: Double
    var startY: Double
    var endX: Double
    var endY: Double
    /// The whole curve as JSON `[TapePoint]`. Nil for a straight strip (start to end).
    var pathData: Data?
    /// Stacking order: higher draws on top.
    var order: Int
    var placedAt: Date

    init(id: UUID = UUID(), entryID: UUID, assetID: String,
         startX: Double, startY: Double, endX: Double, endY: Double, pathData: Data? = nil,
         order: Int, placedAt: Date = .now) {
        self.id = id
        self.entryID = entryID
        self.assetID = assetID
        self.startX = startX
        self.startY = startY
        self.endX = endX
        self.endY = endY
        self.pathData = pathData
        self.order = order
        self.placedAt = placedAt
    }
}
