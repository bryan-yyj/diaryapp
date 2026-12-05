import Foundation
import SwiftData

@Model
final class Entry {
    @Attribute(.unique) var id: UUID
    var note: String
    /// The prompt question the writer popped, shown under the date. Not part of the note.
    var question: String?
    var createdAt: Date
    /// Calendar day the entry belongs to ("yyyy-MM-dd"), fixed at creation so
    /// travel or a time-zone change never moves it to another day.
    var dayKey: String
    /// Base name of the photo file in `PhotoStore`, if the entry has a photo.
    var photoFileName: String?
    var isLocked: Bool
    /// The face picked on saving, 1 (very sad) to 5 (happy). Nil if skipped. See `Mood`.
    var mood: Int?
    /// Text and pictures in page order (`PageContent`, encoded). Nil for a page without
    /// pictures, and for older entries, whose one photo sits above the note.
    var layout: Data?

    init(note: String, photoFileName: String?, isLocked: Bool, question: String? = nil, mood: Int? = nil, createdAt: Date = .now) {
        self.id = UUID()
        self.note = note
        self.question = question
        self.createdAt = createdAt
        self.dayKey = DayKey.make(createdAt)
        self.photoFileName = photoFileName
        self.isLocked = isLocked
        self.mood = mood
    }

    /// A page with text and pictures mixed. `note` keeps all the writing for the timeline,
    /// and `photoFileName` the first picture.
    convenience init(content: PageContent, isLocked: Bool, question: String? = nil, mood: Int? = nil, createdAt: Date = .now) {
        self.init(note: content.text, photoFileName: content.blocks.first?.photo, isLocked: isLocked,
                  question: question, mood: mood, createdAt: createdAt)
        if !content.blocks.isEmpty { layout = try? JSONEncoder().encode(content) }
    }

    /// The page as it reads, top to bottom.
    var page: PageContent {
        if let layout, let content = try? JSONDecoder().decode(PageContent.self, from: layout) { return content }
        if let photoFileName { return PageContent(blocks: [PageBlock(photo: photoFileName, text: note)]) }
        return PageContent(lead: note)
    }

    /// Every photo file the entry owns.
    var photoNames: [String] { page.blocks.map(\.photo).filter { !$0.isEmpty } }
}

enum DayKey {
    static func make(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
