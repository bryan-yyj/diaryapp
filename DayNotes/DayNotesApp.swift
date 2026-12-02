import SwiftUI
import SwiftData

@main
struct DayNotesApp: App {
    let container: ModelContainer

    init() {
        PhotoStore.prepare()
        do {
            let config = ModelConfiguration(
                schema: Schema([Entry.self]),
                url: PhotoStore.baseDirectory.appendingPathComponent("diary.store")
            )
            container = try ModelContainer(for: Entry.self, configurations: config)
        } catch {
            fatalError("Could not open the diary store.")
        }
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .preferredColorScheme(.light)
                .tint(Ink.graphite)
        }
        .modelContainer(container)
    }
}
