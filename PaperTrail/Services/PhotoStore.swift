import UIKit

/// Journal photo copies and thumbnails, kept in the app's own protected storage.
enum PhotoStore {
    static let backupKey = "backupEnabled"

    /// The folder keeps the app's first internal name: renaming it would hide existing diaries.
    static var baseDirectory: URL {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DayNotes", isDirectory: true)
    }

    private static var photosDirectory: URL {
        baseDirectory.appendingPathComponent("Photos", isDirectory: true)
    }

    static func prepare() {
        try? FileManager.default.createDirectory(
            at: photosDirectory,
            withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.complete]
        )
        protectExistingFiles()
        applyBackupPreference()
    }

    /// Gives complete file protection to what is already on disk, the diary database included.
    /// Creation attributes alone don't reach folders and files that exist already.
    static func protectExistingFiles() {
        let manager = FileManager.default
        let inside = (try? manager.contentsOfDirectory(at: baseDirectory, includingPropertiesForKeys: nil)) ?? []
        for url in [baseDirectory] + inside {
            try? manager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
        }
    }

    /// Diary data is excluded from device backups unless the user opted in.
    static func applyBackupPreference() {
        var url = baseDirectory
        var values = URLResourceValues()
        values.isExcludedFromBackup = !UserDefaults.standard.bool(forKey: backupKey)
        try? url.setResourceValues(values)
    }

    private static func url(_ name: String, thumb: Bool) -> URL {
        photosDirectory.appendingPathComponent(thumb ? "\(name)_thumb.jpg" : "\(name).jpg")
    }

    /// Saves a full-size copy and a thumbnail. Returns the base name, or nil on failure.
    static func save(_ image: UIImage) -> String? {
        let name = UUID().uuidString
        guard
            let full = resized(image, maxDimension: 2000).jpegData(compressionQuality: 0.85),
            let thumb = resized(image, maxDimension: 700).jpegData(compressionQuality: 0.8)
        else { return nil }
        do {
            try full.write(to: url(name, thumb: false), options: .completeFileProtection)
            try thumb.write(to: url(name, thumb: true), options: .completeFileProtection)
            return name
        } catch {
            delete(name)   // never leave half a photo behind
            return nil
        }
    }

    static func load(_ name: String, thumb: Bool) async -> UIImage? {
        let path = url(name, thumb: thumb).path
        return await Task.detached(priority: .userInitiated) {
            UIImage(contentsOfFile: path)
        }.value
    }

    static func delete(_ name: String?) {
        guard let name else { return }
        try? FileManager.default.removeItem(at: url(name, thumb: false))
        try? FileManager.default.removeItem(at: url(name, thumb: true))
    }

    private static func resized(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        let scale = min(1, maxDimension / longest)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
