// xcode: set sdk=iOS

import SwiftUI
import SwiftData

@main
struct PaperTrailApp: App {
    let container: ModelContainer
    @State private var store = StoreManager(backend: StoreKitBackend())
    @AppStorage(Theme.storageKey) private var themeKey = Theme.paper.rawValue

    init() {
        PhotoStore.prepare()
        do {
            let config = ModelConfiguration(
                schema: Schema([Entry.self, StickerPlacement.self, TapePlacement.self]),
                url: PhotoStore.baseDirectory.appendingPathComponent("diary.store"),
                cloudKitDatabase: .none   // the diary never syncs, whatever capabilities are added
            )
            container = try ModelContainer(for: Entry.self, StickerPlacement.self, TapePlacement.self, configurations: config)
        } catch {
            fatalError("Could not open the diary store.")
        }
        PhotoStore.protectExistingFiles()   // now that the database files exist
        #if DEBUG
        SampleData.seedIfNeeded(container.mainContext)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .preferredColorScheme(.light)
                .tint((Theme(rawValue: themeKey) ?? .paper).palette.graphite)
                .environment(store)
                .task { await store.start() }
                // Hide the diary from the app switcher and its saved snapshot.
                .onReceive(NotificationCenter.default.publisher(for: UIScene.willDeactivateNotification)) { note in
                    // The App Store's own sheets also deactivate the app; never sit on top of them.
                    guard store.busyProductID == nil, !store.isRestoring else { return }
                    PrivacyCover.show(on: note.object as? UIWindowScene)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIScene.didEnterBackgroundNotification)) { note in
                    PrivacyCover.show(on: note.object as? UIWindowScene)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIScene.didActivateNotification)) { _ in
                    PrivacyCover.hide()
                    Task { await store.refreshEntitlements() }   // catch refunds made while away
                }
        }
        .modelContainer(container)
    }
}

/// A blank sheet of paper over everything (sheets and camera included) while the app isn't in use.
/// A separate window, because a view overlay would sit underneath presented screens.
@MainActor
enum PrivacyCover {
    private(set) static var window: UIWindow?

    static func show(on scene: UIWindowScene?) {
        guard window == nil, let scene else { return }
        let cover = UIWindow(windowScene: scene)
        cover.windowLevel = .alert + 1
        cover.isUserInteractionEnabled = false
        let page = UIViewController()
        page.view.backgroundColor = UIColor(Ink.paper)
        cover.rootViewController = page
        cover.isHidden = false
        window = cover
    }

    static func hide() {
        window?.isHidden = true
        window = nil
    }
}
