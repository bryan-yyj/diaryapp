import UIKit

/// A page still being written. Kept on disk so it survives leaving or closing the app.
struct EntryDraft: Codable, Equatable {
    var note = ""
    var isLocked = false
    /// The prompt question the writer popped.
    var pinned: String?
    var stickers: [PlacedSticker] = []
    var tapes: [PlacedTape] = []
    var hasPhoto = false
    /// The editor was on screen when this was written, so reopen it on the next launch.
    var wasOpen = false
    /// The face chosen so far (see `Mood`). A face alone doesn't make a page.
    var mood: Int?
    /// Pictures and the writing under each; `note` is the writing above the first.
    /// Nil in drafts from before pictures could go between the text.
    var blocks: [PageBlock]?

    /// Nothing worth keeping: a lock or a question alone doesn't make a page.
    var isEmpty: Bool {
        !hasPhoto && (blocks ?? []).isEmpty && stickers.isEmpty && tapes.isEmpty
            && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// The one unfinished page, stored beside the diary with the same protection: complete file
/// protection, and left out of backups unless the writer turned backups on. Never logged.
enum DraftStore {
    static var directory: URL { PhotoStore.baseDirectory.appendingPathComponent("Draft", isDirectory: true) }

    private static func textURL(_ dir: URL) -> URL { dir.appendingPathComponent("draft.json") }
    /// `id` nil is the single photo of an older draft.
    private static func photoURL(_ dir: URL, _ id: UUID? = nil) -> URL {
        dir.appendingPathComponent(id.map { "draft-\($0.uuidString).jpg" } ?? "draft.jpg")
    }

    private static func prepare(_ dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true,
                                                 attributes: [.protectionKey: FileProtectionType.complete])
    }

    /// Writes the draft, or removes it entirely if there is nothing on the page.
    static func save(_ draft: EntryDraft, in dir: URL = directory) {
        guard !draft.isEmpty else { clear(in: dir); return }
        prepare(dir)
        guard let data = try? JSONEncoder().encode(draft) else { return }
        try? data.write(to: textURL(dir), options: [.atomic, .completeFileProtection])
    }

    static func load(in dir: URL = directory) -> EntryDraft? {
        guard let data = try? Data(contentsOf: textURL(dir)),
              let draft = try? JSONDecoder().decode(EntryDraft.self, from: data),
              !draft.isEmpty
        else { return nil }
        return draft
    }

    static func savePhoto(_ image: UIImage?, id: UUID? = nil, in dir: URL = directory) {
        guard let data = image?.jpegData(compressionQuality: 0.9) else {
            try? FileManager.default.removeItem(at: photoURL(dir, id))
            return
        }
        prepare(dir)
        try? data.write(to: photoURL(dir, id), options: [.atomic, .completeFileProtection])
    }

    static func loadPhoto(id: UUID? = nil, in dir: URL = directory) -> UIImage? {
        UIImage(contentsOfFile: photoURL(dir, id).path)
    }

    static func clear(in dir: URL = directory) {
        try? FileManager.default.removeItem(at: textURL(dir))
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "jpg" && file.lastPathComponent.hasPrefix("draft") {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
