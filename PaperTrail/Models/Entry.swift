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

    init(note: String, photoFileName: String?, isLocked: Bool, question: String? = nil, createdAt: Date = .now) {
        self.id = UUID()
        self.note = note
        self.question = question
        self.createdAt = createdAt
        self.dayKey = DayKey.make(createdAt)
        self.photoFileName = photoFileName
        self.isLocked = isLocked
    }
}

enum DayKey {
    static func make(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
