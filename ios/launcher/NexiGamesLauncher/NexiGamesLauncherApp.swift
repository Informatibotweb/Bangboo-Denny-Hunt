import SwiftUI

@main
struct NexiGamesLauncherApp: App {
    @StateObject private var store = ReleaseStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .task { await store.check() }
        }
    }
}
