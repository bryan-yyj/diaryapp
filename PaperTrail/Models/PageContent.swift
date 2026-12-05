import Foundation

/// A picture on the page and the writing that follows it.
struct PageBlock: Codable, Equatable, Identifiable {
    var id = UUID()
    /// The saved photo's name in `PhotoStore`. Empty while the page is still a draft.
    var photo = ""
    var text = ""
    /// How big the picture is, as a share of full size. Nil is full size. See `PictureSize`.
    var scale: Double?

    var size: Double { PictureSize.clamped(scale ?? 1) }
}

/// Resizing a picture by its corners. Width and height always change together, so its
/// shape, and what shows inside it, stay the same.
enum PictureSize {
    /// From a bit under half size up to the full width of the page.
    static let range: ClosedRange<Double> = 0.4...1

    static func clamped(_ scale: Double) -> Double {
        min(max(scale, range.lowerBound), range.upperBound)
    }

    /// The new size after dragging a corner by (`dx`, `dy`). `right` and `bottom` say which
    /// corner: dragging away from the middle grows. The picture stays centred, so a sideways
    /// drag counts for both sides; whichever direction moved more wins.
    static func dragged(from start: Double, dx: Double, dy: Double, right: Bool, bottom: Bool,
                        fullWidth: Double, fullHeight: Double) -> Double {
        guard fullWidth > 0, fullHeight > 0 else { return clamped(start) }
        let across = (right ? dx : -dx) * 2 / fullWidth
        let down = (bottom ? dy : -dy) / fullHeight
        return clamped(start + (abs(across) > abs(down) ? across : down))
    }
}

/// What is written on a page, top to bottom: text, then any number of picture-and-text blocks.
struct PageContent: Codable, Equatable {
    /// The writing above the first picture.
    var lead = ""
    var blocks: [PageBlock] = []

    /// Where the writing cursor was: in the lead (`block` nil) or under a picture.
    struct Caret: Equatable {
        var block: UUID?
        /// UTF-16 offset into that text.
        var offset: Int
    }

    /// All the writing, for the timeline and for checking whether anything was written.
    var text: String {
        ([lead] + blocks.map(\.text))
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .joined(separator: "\n")
    }

    /// Drops a picture in at the cursor, splitting the writing there. With no cursor it goes
    /// after everything written. Returns the new block, whose text is what followed the cursor.
    @discardableResult
    mutating func insertPhoto(id: UUID = UUID(), at caret: Caret? = nil) -> UUID {
        let index = caret?.block.flatMap { wanted in blocks.firstIndex { $0.id == wanted } }
        // A cursor in a picture that has since been removed counts as no cursor.
        let known = caret.flatMap { $0.block == nil || index != nil ? $0 : nil }
        let target: Int? = known != nil ? index : (blocks.isEmpty ? nil : blocks.count - 1)

        let whole = target.map { blocks[$0].text } ?? lead
        let offset = min(max(known?.offset ?? whole.utf16.count, 0), whole.utf16.count)
        let cut = String.Index(utf16Offset: offset, in: whole)
        let before = String(whole[..<cut]).trimmingTrailingNewlines()
        let after = String(String(whole[cut...]).drop(while: \.isNewline))

        if let target { blocks[target].text = before } else { lead = before }
        blocks.insert(PageBlock(id: id, text: after), at: target.map { $0 + 1 } ?? 0)
        return id
    }

    /// Changes the writing under a picture. Does nothing if the picture is gone.
    mutating func setText(_ text: String, under id: UUID) {
        guard let i = blocks.firstIndex(where: { $0.id == id }) else { return }
        blocks[i].text = text
    }

    mutating func resize(_ id: UUID, to scale: Double) {
        guard let i = blocks.firstIndex(where: { $0.id == id }) else { return }
        let size = PictureSize.clamped(scale)
        blocks[i].scale = size >= 0.999 ? nil : size
    }

    /// Takes a picture off the page and joins the writing around it back together.
    mutating func removePhoto(_ id: UUID) {
        guard let i = blocks.firstIndex(where: { $0.id == id }) else { return }
        let below = blocks.remove(at: i).text
        if i > 0 {
            blocks[i - 1].text = Self.join(blocks[i - 1].text, below)
        } else {
            lead = Self.join(lead, below)
        }
    }

    private static func join(_ a: String, _ b: String) -> String {
        if a.isEmpty { return b }
        if b.isEmpty { return a }
        return a + "\n" + b
    }
}

private extension String {
    func trimmingTrailingNewlines() -> String {
        var s = self
        while s.last?.isNewline == true { s.removeLast() }
        return s
    }
}
